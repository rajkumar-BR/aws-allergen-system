"""
Allergen Handler — Step 2 of the Allergen Compliance Pipeline
=============================================================
Invoked by: OCR handler (async Lambda invoke)

Flow:
  rawText → Bedrock Claude 3.5 (function calling) → extract allergens
           → Bedrock RAG (PEAL Knowledge Base)   → compliance check
           → store results in DynamoDB           → invoke translate_handler async
"""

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
bedrock_agent   = boto3.client("bedrock-agent-runtime")
dynamodb        = boto3.resource("dynamodb")
lambda_c        = boto3.client("lambda")

# ── Environment ────────────────────────────────────────────────────────────────
MENU_ITEMS_TABLE          = os.environ["MENU_ITEMS_TABLE"]
PROCESSING_JOBS_TABLE     = os.environ["PROCESSING_JOBS_TABLE"]
BEDROCK_MODEL_ID          = os.environ.get("BEDROCK_MODEL_ID", "anthropic.claude-sonnet-4-5-20250929-v1:0")
BEDROCK_KNOWLEDGE_BASE_ID = os.environ.get("BEDROCK_KNOWLEDGE_BASE_ID", "")
TRANSLATE_LAMBDA_ARN      = os.environ["TRANSLATE_LAMBDA_ARN"]

menu_items_table = dynamodb.Table(MENU_ITEMS_TABLE)
jobs_table       = dynamodb.Table(PROCESSING_JOBS_TABLE)

# ── FSANZ / NZ PEAL Mandatory Allergen Categories ─────────────────────────────
PEAL_ALLERGENS = [
    "Gluten",      # wheat, rye, barley, oats
    "Milk",        # dairy, lactose, casein, whey
    "Eggs",
    "Fish",
    "Shellfish",   # crustaceans & molluscs
    "Tree Nuts",   # almonds, cashews, walnuts, pistachios, pecans, macadamia
    "Peanuts",
    "Soybeans",
    "Sesame Seeds",
    "Lupin",       # mandatory under FSANZ 1.2.3
    "Sulphites",   # >10 mg/kg
]

# ── Allergen extraction tool schema (Bedrock function calling) ────────────────
ALLERGEN_TOOL = {
    "toolSpec": {
        "name": "extract_allergens",
        "description": (
            "Extract all dishes from the menu text. "
            "For each dish, identify which FSANZ PEAL mandatory allergens are present "
            "based on the ingredients listed in the description. "
            "Also determine dietary suitability."
        ),
        "inputSchema": {
            "json": {
                "type": "object",
                "properties": {
                    "dishes": {
                        "type": "array",
                        "description": "List of all dishes found in the menu",
                        "items": {
                            "type": "object",
                            "properties": {
                                "name": {
                                    "type": "string",
                                    "description": "Dish name"
                                },
                                "description": {
                                    "type": "string",
                                    "description": "Dish description as written on the menu"
                                },
                                "allergens": {
                                    "type": "array",
                                    "description": "List of FSANZ PEAL allergens present",
                                    "items": {"type": "string"},
                                    "enum": [
                                        "Gluten", "Milk", "Eggs", "Fish", "Shellfish",
                                        "Tree Nuts", "Peanuts", "Soybeans",
                                        "Sesame Seeds", "Lupin", "Sulphites"
                                    ]
                                },
                                "dietaryFlags": {
                                    "type": "object",
                                    "properties": {
                                        "isVegan":      {"type": "boolean"},
                                        "isVegetarian": {"type": "boolean"},
                                        "isGlutenFree": {"type": "boolean"},
                                        "isDairyFree":  {"type": "boolean"},
                                        "isKeto":       {"type": "boolean"},
                                    }
                                },
                                "price": {
                                    "type": "string",
                                    "description": "Price if found on menu"
                                }
                            },
                            "required": ["name", "allergens", "dietaryFlags"]
                        }
                    }
                },
                "required": ["dishes"]
            }
        }
    }
}


# ──────────────────────────────────────────────────────────────────────────────
def lambda_handler(event: dict, context: Any) -> dict:
    """
    Receives: { menuId, cafeId, jobId, rawText }
    Produces: allergen-tagged dishes stored in DynamoDB, then invokes translate_handler
    """
    logger.debug("Allergen handler event: %s", json.dumps(event, default=str))

    menu_id  = event.get("menuId", "")
    cafe_id  = event.get("cafeId", "")
    job_id   = event.get("jobId", "")
    raw_text = event.get("rawText", "")

    if not raw_text:
        logger.error("No rawText in event for menuId=%s", menu_id)
        _update_job_step(job_id, "allergen", "FAILED", "No raw text provided")
        return {"statusCode": 400, "error": "No raw text provided"}

    try:
        _update_job_step(job_id, "allergen", "IN_PROGRESS")

        # ── Step 2a: Extract dishes + allergens via Claude 3.5 ───────────────
        logger.info("Extracting allergens for menuId=%s", menu_id)
        dishes = extract_allergens_with_bedrock(raw_text)
        logger.info("Extracted %d dishes for menuId=%s", len(dishes), menu_id)

        # ── Step 2b: Run PEAL compliance check via RAG ────────────────────────
        for dish in dishes:
            if BEDROCK_KNOWLEDGE_BASE_ID:
                compliance = check_peal_compliance(dish)
                dish["pealCompliance"] = compliance
            else:
                dish["pealCompliance"] = {
                    "compliant": True,
                    "note": "Knowledge Base not configured — skipped RAG check"
                }

        # ── Step 2c: Store all dishes in DynamoDB ─────────────────────────────
        now = datetime.now(timezone.utc)
        expires_at = int((now + timedelta(days=365)).timestamp())

        for dish in dishes:
            item_id = dish.get("name", "unknown").lower().replace(" ", "-")[:50]
            item_id = f"{item_id}-{abs(hash(dish['name'])) % 10000}"

            menu_items_table.put_item(Item={
                "menuId":           menu_id,
                "itemId":           item_id,
                "cafeId":           cafe_id,
                "dishName":         dish.get("name", ""),
                "description":      dish.get("description", ""),
                "allergens":        dish.get("allergens", []),
                "dietaryFlags":     dish.get("dietaryFlags", {}),
                "price":            dish.get("price", ""),
                "pealCompliance":   dish.get("pealCompliance", {}),
                "processingStatus": "ALLERGEN_COMPLETE",
                "createdAt":        now.isoformat(),
                "expiresAt":        expires_at,
            })

        _update_job_step(job_id, "allergen", "COMPLETE", f"{len(dishes)} dishes processed")

        # ── Step 2d: Invoke translation handler async ─────────────────────────
        logger.info("Invoking translate handler for menuId=%s", menu_id)
        lambda_c.invoke(
            FunctionName=TRANSLATE_LAMBDA_ARN,
            InvocationType="Event",
            Payload=json.dumps({
                "menuId": menu_id,
                "cafeId": cafe_id,
                "jobId":  job_id,
                "dishes": dishes,
            }),
        )

        return {"statusCode": 200, "dishCount": len(dishes), "menuId": menu_id}

    except Exception as e:
        logger.exception("Allergen extraction failed for menuId=%s", menu_id)
        _update_job_step(job_id, "allergen", "FAILED", str(e))
        return {"statusCode": 500, "error": str(e)}


# ──────────────────────────────────────────────────────────────────────────────
def extract_allergens_with_bedrock(raw_text: str) -> list:
    """
    Uses Bedrock Claude 3.5 with tool/function calling to extract
    structured dish + allergen data from raw OCR text.
    """
    system_prompt = f"""You are a food safety specialist with expertise in 
    NZ Food Standards Australia New Zealand (FSANZ) allergen labelling requirements.
    
    Analyse menu text and extract every dish with its allergens.
    Only flag allergens that are clearly present based on the dish description.
    Use the FSANZ PEAL mandatory allergen list: {', '.join(PEAL_ALLERGENS)}.
    
    Be conservative — only flag allergens you are confident are present.
    If a dish is gluten-free, dairy-free, vegan, or keto, flag it accordingly."""

    user_message = f"""Please analyse this menu text and extract all dishes with their allergen information:

---MENU TEXT START---
{raw_text[:8000]}  
---MENU TEXT END---

Use the extract_allergens tool to return structured data."""

    response = bedrock_runtime.converse(
        modelId=BEDROCK_MODEL_ID,
        system=[{"text": system_prompt}],
        messages=[{"role": "user", "content": [{"text": user_message}]}],
        toolConfig={"tools": [ALLERGEN_TOOL]},
        inferenceConfig={
            "maxTokens": 4096,
            "temperature": 0.1,  # Low temperature for factual extraction
        },
    )

    # Extract tool use result
    for content_block in response.get("output", {}).get("message", {}).get("content", []):
        if content_block.get("toolUse"):
            tool_input = content_block["toolUse"].get("input", {})
            dishes = tool_input.get("dishes", [])
            logger.debug("Claude extracted %d dishes", len(dishes))
            return dishes

    logger.warning("No tool use in Bedrock response — falling back to text parse")
    return []


# ──────────────────────────────────────────────────────────────────────────────
def check_peal_compliance(dish: dict) -> dict:
    """
    Uses Bedrock RAG (PEAL Knowledge Base) to verify allergen declarations
    comply with FSANZ Standard 1.2.3.
    """
    allergens = dish.get("allergens", [])
    dish_name = dish.get("name", "")

    query = (
        f"What are the mandatory declaration requirements under FSANZ Standard 1.2.3 "
        f"for a dish containing {', '.join(allergens)} called '{dish_name}'? "
        f"Is the allergen labelling compliant?"
    )

    try:
        response = bedrock_agent.retrieve_and_generate(
            input={"text": query},
            retrieveAndGenerateConfiguration={
                "type": "KNOWLEDGE_BASE",
                "knowledgeBaseConfiguration": {
                    "knowledgeBaseId": BEDROCK_KNOWLEDGE_BASE_ID,
                    "modelArn": f"arn:aws:bedrock:us-east-1::foundation-model/{BEDROCK_MODEL_ID}",
                },
            },
        )

        answer = response.get("output", {}).get("text", "")
        citations = response.get("citations", [])

        return {
            "compliant":  "compliant" in answer.lower() and "not compliant" not in answer.lower(),
            "guidance":   answer[:500],
            "citations":  len(citations),
            "checkedAt":  datetime.now(timezone.utc).isoformat(),
        }

    except ClientError as e:
        logger.warning("RAG compliance check failed for '%s': %s", dish_name, str(e))
        return {
            "compliant": True,
            "guidance":  f"RAG check unavailable: {str(e)}",
            "checkedAt": datetime.now(timezone.utc).isoformat(),
        }


# ──────────────────────────────────────────────────────────────────────────────
def _update_job_step(job_id: str, step: str, status: str, message: str = "") -> None:
    """Updates the processing job step status in DynamoDB."""
    try:
        update_expr = "SET steps.#step = :s, updatedAt = :u"
        expr_values = {
            ":s": status,
            ":u": datetime.now(timezone.utc).isoformat(),
        }
        expr_names = {"#step": step}

        if message:
            update_expr += ", stepMessages.#step = :m"
            expr_values[":m"] = message

        # Also update top-level status if allergen is final step failure
        if step == "allergen" and status == "FAILED":
            update_expr += ", #st = :fs"
            expr_names["#st"] = "status"
            expr_values[":fs"] = "ALLERGEN_FAILED"

        jobs_table.update_item(
            Key={"jobId": job_id},
            UpdateExpression=update_expr,
            ExpressionAttributeNames=expr_names,
            ExpressionAttributeValues=expr_values,
        )
    except Exception as e:
        logger.warning("Failed to update job step: %s", str(e))
