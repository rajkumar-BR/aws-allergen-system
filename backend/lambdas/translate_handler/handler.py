"""
Translation Handler — Step 3 of the Allergen Compliance Pipeline
================================================================
Invoked by: Allergen handler (async Lambda invoke)

Flow:
  dishes[] → Bedrock Claude 3.5 (context-aware culinary translation)
           → cache in DynamoDB translations table (avoid re-translating)
           → update menu_items with translations
           → mark job COMPLETE
           
Languages: Spanish (es), German (de), Japanese (ja), Mandarin Chinese (zh)
"""

import hashlib
import json
import logging
import os
from datetime import datetime, timezone, timedelta
from typing import Any

import boto3
from botocore.exceptions import ClientError

# ── Logging ────────────────────────────────────────────────────────────────────
log_level = os.environ.get("LOG_LEVEL", "INFO").upper()
logger = logging.getLogger(__name__)
logger.setLevel(getattr(logging, log_level, logging.INFO))

# ── AWS Clients ────────────────────────────────────────────────────────────────
bedrock_runtime = boto3.client("bedrock-runtime")
dynamodb        = boto3.resource("dynamodb")

# ── Environment ────────────────────────────────────────────────────────────────
MENU_ITEMS_TABLE      = os.environ["MENU_ITEMS_TABLE"]
TRANSLATIONS_TABLE    = os.environ["TRANSLATIONS_TABLE"]
PROCESSING_JOBS_TABLE = os.environ["PROCESSING_JOBS_TABLE"]
BEDROCK_MODEL_ID      = os.environ.get("BEDROCK_MODEL_ID", "anthropic.claude-sonnet-4-5-20250929-v1:0")
TARGET_LANGUAGES_STR  = os.environ.get("TARGET_LANGUAGES", "es,de,ja,zh")

TARGET_LANGUAGES = [lang.strip() for lang in TARGET_LANGUAGES_STR.split(",")]

LANGUAGE_NAMES = {
    "es": "Spanish",
    "de": "German",
    "ja": "Japanese",
    "zh": "Mandarin Chinese",
    "fr": "French",
    "ko": "Korean",
    "it": "Italian",
}

menu_items_table  = dynamodb.Table(MENU_ITEMS_TABLE)
translations_table = dynamodb.Table(TRANSLATIONS_TABLE)
jobs_table         = dynamodb.Table(PROCESSING_JOBS_TABLE)


# ──────────────────────────────────────────────────────────────────────────────
def lambda_handler(event: dict, context: Any) -> dict:
    """
    Receives: { menuId, cafeId, jobId, dishes[] }
    Produces: translations stored, menu_items updated, job marked COMPLETE
    """
    logger.debug("Translate handler event keys: %s", list(event.keys()))

    menu_id = event.get("menuId", "")
    cafe_id = event.get("cafeId", "")
    job_id  = event.get("jobId", "")
    dishes  = event.get("dishes", [])

    if not dishes:
        logger.warning("No dishes to translate for menuId=%s", menu_id)
        _finalize_job(job_id, "COMPLETE", "No dishes to translate")
        return {"statusCode": 200, "message": "No dishes to translate"}

    try:
        _update_job_step(job_id, "translate", "IN_PROGRESS")

        translated_count = 0

        for dish in dishes:
            dish_name = dish.get("name", "")
            description = dish.get("description", "")

            if not dish_name:
                continue

            # Translate name + description for all target languages
            dish_translations = translate_dish(dish_name, description)

            # Build itemId (same logic as allergen handler)
            item_id = dish_name.lower().replace(" ", "-")[:50]
            item_id = f"{item_id}-{abs(hash(dish_name)) % 10000}"

            # Update the menu item with translations
            menu_items_table.update_item(
                Key={"menuId": menu_id, "itemId": item_id},
                UpdateExpression="SET translations = :t, processingStatus = :s, updatedAt = :u",
                ExpressionAttributeValues={
                    ":t": dish_translations,
                    ":s": "COMPLETE",
                    ":u": datetime.now(timezone.utc).isoformat(),
                },
            )

            translated_count += 1
            logger.debug("Translated dish: %s", dish_name)

        _update_job_step(job_id, "translate", "COMPLETE", f"{translated_count} dishes translated")
        _finalize_job(job_id, "COMPLETE")

        logger.info(
            "Translation complete for menuId=%s — %d/%d dishes translated",
            menu_id, translated_count, len(dishes)
        )

        return {
            "statusCode": 200,
            "menuId": menu_id,
            "dishesTranslated": translated_count,
        }

    except Exception as e:
        logger.exception("Translation failed for menuId=%s", menu_id)
        _update_job_step(job_id, "translate", "FAILED", str(e))
        _finalize_job(job_id, "TRANSLATION_FAILED", str(e))
        return {"statusCode": 500, "error": str(e)}


# ──────────────────────────────────────────────────────────────────────────────
def translate_dish(dish_name: str, description: str) -> dict:
    """
    Translates a single dish name + description into all TARGET_LANGUAGES.
    Checks the DynamoDB cache first — uses Bedrock only on cache miss.
    Returns: { "es": { "name": "...", "description": "..." }, "ja": {...}, ... }
    """
    translations = {}

    for lang_code in TARGET_LANGUAGES:
        lang_name = LANGUAGE_NAMES.get(lang_code, lang_code)

        # Check translation cache
        cached = _get_cached_translation(dish_name, description, lang_code)
        if cached:
            translations[lang_code] = cached
            logger.debug("Cache hit: %s → %s", dish_name, lang_code)
            continue

        # Call Bedrock for translation
        try:
            result = translate_with_bedrock(dish_name, description, lang_code, lang_name)
            translations[lang_code] = result

            # Cache the result (30-day TTL)
            _cache_translation(dish_name, description, lang_code, result)

        except ClientError as e:
            logger.warning("Translation failed for lang=%s dish='%s': %s", lang_code, dish_name, str(e))
            translations[lang_code] = {
                "name":        dish_name,
                "description": description,
                "error":       str(e),
            }

    return translations


# ──────────────────────────────────────────────────────────────────────────────
def translate_with_bedrock(dish_name: str, description: str,
                            lang_code: str, lang_name: str) -> dict:
    """
    Context-aware culinary translation using Bedrock Claude 3.5.
    Preserves culinary terms (e.g. Chowder, Ribeye, Crème brûlée).
    """
    system_prompt = """You are a professional culinary translator specialising in 
    restaurant menu translation. Your translations must:
    
    1. Preserve the culinary meaning and cultural context of dish names
    2. Keep internationally recognised culinary terms in their original form 
       (e.g. 'Ribeye', 'Chowder', 'Crème brûlée', 'Sashimi') unless they have 
       a common local equivalent
    3. Be natural and appetising — not a literal word-for-word translation
    4. Be concise — menu descriptions should remain readable at a glance
    
    Return ONLY a valid JSON object with keys "name" and "description". No other text."""

    user_message = f"""Translate the following menu item into {lang_name}:

Dish name: {dish_name}
Description: {description}

Return JSON format: {{"name": "translated name", "description": "translated description"}}"""

    response = bedrock_runtime.converse(
        modelId=BEDROCK_MODEL_ID,
        system=[{"text": system_prompt}],
        messages=[{"role": "user", "content": [{"text": user_message}]}],
        inferenceConfig={
            "maxTokens": 512,
            "temperature": 0.2,
        },
    )

    response_text = (
        response.get("output", {})
        .get("message", {})
        .get("content", [{}])[0]
        .get("text", "{}")
        .strip()
    )

    # Extract JSON from response (Claude sometimes wraps in markdown code blocks)
    if "```" in response_text:
        response_text = response_text.split("```")[1]
        if response_text.startswith("json"):
            response_text = response_text[4:]

    try:
        result = json.loads(response_text)
        return {
            "name":        result.get("name", dish_name),
            "description": result.get("description", description),
        }
    except json.JSONDecodeError:
        logger.warning("Could not parse Bedrock translation response: %s", response_text[:200])
        return {"name": dish_name, "description": description}


# ──────────────────────────────────────────────────────────────────────────────
def _get_cached_translation(dish_name: str, description: str, lang_code: str) -> dict | None:
    """Look up a cached translation in DynamoDB."""
    source_hash = _hash_source(dish_name, description)
    try:
        response = translations_table.get_item(
            Key={"sourceHash": source_hash, "targetLanguage": lang_code}
        )
        item = response.get("Item")
        if item:
            return {"name": item.get("translatedName", ""), "description": item.get("translatedDescription", "")}
    except Exception as e:
        logger.debug("Cache lookup failed: %s", str(e))
    return None


def _cache_translation(dish_name: str, description: str,
                        lang_code: str, result: dict) -> None:
    """Store a translation result in DynamoDB cache (30-day TTL)."""
    source_hash = _hash_source(dish_name, description)
    expires_at  = int((datetime.now(timezone.utc) + timedelta(days=30)).timestamp())
    try:
        translations_table.put_item(Item={
            "sourceHash":           source_hash,
            "targetLanguage":       lang_code,
            "sourceName":           dish_name,
            "sourceDescription":    description,
            "translatedName":       result.get("name", ""),
            "translatedDescription": result.get("description", ""),
            "model":                BEDROCK_MODEL_ID,
            "cachedAt":             datetime.now(timezone.utc).isoformat(),
            "expiresAt":            expires_at,
        })
    except Exception as e:
        logger.debug("Cache write failed (non-critical): %s", str(e))


def _hash_source(dish_name: str, description: str) -> str:
    """Generate a stable hash for cache key."""
    content = f"{dish_name}|{description}"
    return hashlib.sha256(content.encode()).hexdigest()[:32]


# ──────────────────────────────────────────────────────────────────────────────
def _update_job_step(job_id: str, step: str, status: str, message: str = "") -> None:
    try:
        update_expr = "SET steps.#step = :s, updatedAt = :u"
        expr_values = {":s": status, ":u": datetime.now(timezone.utc).isoformat()}
        expr_names  = {"#step": step}

        if message:
            update_expr += ", stepMessages.#step = :m"
            expr_values[":m"] = message

        jobs_table.update_item(
            Key={"jobId": job_id},
            UpdateExpression=update_expr,
            ExpressionAttributeNames=expr_names,
            ExpressionAttributeValues=expr_values,
        )
    except Exception as e:
        logger.warning("Step update failed: %s", str(e))


def _finalize_job(job_id: str, status: str, message: str = "") -> None:
    try:
        jobs_table.update_item(
            Key={"jobId": job_id},
            UpdateExpression="SET #s = :s, completedAt = :c, updatedAt = :u",
            ExpressionAttributeNames={"#s": "status"},
            ExpressionAttributeValues={
                ":s": status,
                ":c": datetime.now(timezone.utc).isoformat(),
                ":u": datetime.now(timezone.utc).isoformat(),
            },
        )
    except Exception as e:
        logger.warning("Job finalize failed: %s", str(e))
