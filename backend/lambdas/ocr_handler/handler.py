"""
OCR Handler — Step 1 of the Allergen Compliance Pipeline
=========================================================
Triggered by:
  1. S3 ObjectCreated event (auto pipeline) when a menu file lands in uploads/
  2. API Gateway POST /upload (presigned URL generation)

Flow:
  Upload → Textract AnalyzeDocument → extract structured text
         → store raw text in DynamoDB → invoke allergen_handler async
"""

import json
import logging
import os
import uuid
from datetime import datetime, timezone, timedelta
from typing import Any

import boto3
from botocore.exceptions import ClientError

# ── Logging ────────────────────────────────────────────────────────────────────
log_level = os.environ.get("LOG_LEVEL", "INFO").upper()
logger = logging.getLogger(__name__)
logger.setLevel(getattr(logging, log_level, logging.INFO))

# ── AWS Clients ────────────────────────────────────────────────────────────────
textract  = boto3.client("textract")
s3        = boto3.client("s3")
dynamodb  = boto3.resource("dynamodb")
lambda_c  = boto3.client("lambda")

# ── Environment ────────────────────────────────────────────────────────────────
MENU_UPLOADS_BUCKET   = os.environ["MENU_UPLOADS_BUCKET"]
PROCESSING_JOBS_TABLE = os.environ["PROCESSING_JOBS_TABLE"]
MENUS_TABLE           = os.environ["MENUS_TABLE"]
ALLERGEN_LAMBDA_ARN   = os.environ["ALLERGEN_LAMBDA_ARN"]

# DynamoDB tables
jobs_table  = dynamodb.Table(PROCESSING_JOBS_TABLE)
menus_table = dynamodb.Table(MENUS_TABLE)


# ──────────────────────────────────────────────────────────────────────────────
def lambda_handler(event: dict, context: Any) -> dict:
    """
    Routes events:
      - S3 trigger  → process_s3_event()
      - API Gateway → handle_api_request()
    """
    logger.debug("Event received: %s", json.dumps(event, default=str))

    # S3 trigger event
    if "Records" in event and event["Records"][0].get("eventSource") == "aws:s3":
        return process_s3_event(event)

    # API Gateway event
    if "httpMethod" in event or "requestContext" in event:
        return handle_api_request(event)

    logger.error("Unknown event shape: %s", list(event.keys()))
    return build_response(400, {"error": "Unknown event source"})


# ──────────────────────────────────────────────────────────────────────────────
def handle_api_request(event: dict) -> dict:
    """
    POST /upload — returns a presigned S3 URL for direct browser upload.
    Body: { "fileName": "menu.pdf", "fileType": "application/pdf", "cafeId": "cafe-001" }
    """
    try:
        body = json.loads(event.get("body") or "{}")
        file_name = body.get("fileName", "")
        file_type = body.get("fileType", "application/octet-stream")
        cafe_id   = body.get("cafeId", "unknown")

        if not file_name:
            return build_response(400, {"error": "fileName is required"})

        # Validate file type
        allowed_types = {
            "application/pdf", "image/jpeg", "image/jpg",
            "image/png", "image/tiff"
        }
        if file_type not in allowed_types:
            return build_response(400, {
                "error": f"Unsupported file type: {file_type}. Allowed: PDF, JPG, PNG, TIFF"
            })

        # Generate unique S3 key
        menu_id  = str(uuid.uuid4())
        s3_key   = f"uploads/{cafe_id}/{menu_id}/{file_name}"

        # Generate presigned PUT URL (15 minute expiry)
        presigned_url = s3.generate_presigned_url(
            "put_object",
            Params={
                "Bucket":      MENU_UPLOADS_BUCKET,
                "Key":         s3_key,
                "ContentType": file_type,
            },
            ExpiresIn=900,
        )

        # Pre-create job record so frontend can poll status immediately
        job_id = str(uuid.uuid4())
        _create_job_record(job_id, menu_id, cafe_id, s3_key, "PENDING_UPLOAD")

        logger.info("Presigned URL generated for cafeId=%s menuId=%s", cafe_id, menu_id)

        return build_response(200, {
            "uploadUrl": presigned_url,
            "s3Key":     s3_key,
            "menuId":    menu_id,
            "jobId":     job_id,
        })

    except ClientError as e:
        logger.exception("AWS error generating presigned URL")
        return build_response(500, {"error": str(e)})
    except Exception as e:
        logger.exception("Unexpected error in handle_api_request")
        return build_response(500, {"error": str(e)})


# ──────────────────────────────────────────────────────────────────────────────
def process_s3_event(event: dict) -> dict:
    """
    Triggered when a menu file lands in the S3 uploads/ prefix.
    Runs Textract, stores extracted text, then invokes allergen handler.
    """
    results = []

    for record in event["Records"]:
        bucket = record["s3"]["bucket"]["name"]
        key    = record["s3"]["object"]["key"]

        logger.info("Processing S3 object: s3://%s/%s", bucket, key)

        # Parse cafeId and menuId from key pattern: uploads/{cafeId}/{menuId}/{filename}
        parts   = key.split("/")
        cafe_id = parts[1] if len(parts) > 1 else "unknown"
        menu_id = parts[2] if len(parts) > 2 else str(uuid.uuid4())
        job_id  = str(uuid.uuid4())

        try:
            # Update or create job record
            _create_job_record(job_id, menu_id, cafe_id, key, "OCR_IN_PROGRESS")

            # ── Run Textract ────────────────────────────────────────────────
            extracted_text = run_textract(bucket, key)

            # ── Store raw OCR result in DynamoDB menus table ────────────────
            menus_table.put_item(Item={
                "menuId":        menu_id,
                "cafeId":        cafe_id,
                "s3Key":         key,
                "rawText":       extracted_text,
                "uploadDate":    datetime.now(timezone.utc).isoformat(),
                "processingStatus": "OCR_COMPLETE",
                "expiresAt":     int((datetime.now(timezone.utc) + timedelta(days=365)).timestamp()),
            })

            # ── Update job status ───────────────────────────────────────────
            _update_job_status(job_id, "OCR_COMPLETE", {
                "textLength": len(extracted_text),
                "s3Key": key,
            })

            # ── Invoke allergen handler asynchronously ──────────────────────
            logger.info("Invoking allergen handler for menuId=%s", menu_id)
            lambda_c.invoke(
                FunctionName=ALLERGEN_LAMBDA_ARN,
                InvocationType="Event",  # Async
                Payload=json.dumps({
                    "menuId":  menu_id,
                    "cafeId":  cafe_id,
                    "jobId":   job_id,
                    "rawText": extracted_text,
                }),
            )

            results.append({"menuId": menu_id, "status": "OCR_COMPLETE"})
            logger.info("OCR complete for menuId=%s, chars=%d", menu_id, len(extracted_text))

        except Exception as e:
            logger.exception("OCR failed for key=%s", key)
            _update_job_status(job_id, "OCR_FAILED", {"error": str(e)})
            results.append({"menuId": menu_id, "status": "OCR_FAILED", "error": str(e)})

    return build_response(200, {"results": results})


# ──────────────────────────────────────────────────────────────────────────────
def run_textract(bucket: str, key: str) -> str:
    """
    Calls Textract AnalyzeDocument with FORMS and TABLES features.
    Returns all extracted text as a single string.
    """
    logger.debug("Starting Textract for s3://%s/%s", bucket, key)

    response = textract.analyze_document(
        Document={"S3Object": {"Bucket": bucket, "Name": key}},
        FeatureTypes=["FORMS", "TABLES"],
    )

    # Extract LINE blocks (preserves reading order better than WORD)
    lines = []
    for block in response.get("Blocks", []):
        if block["BlockType"] == "LINE":
            lines.append(block["Text"])

    extracted = "\n".join(lines)
    logger.debug("Textract extracted %d lines", len(lines))
    return extracted


# ──────────────────────────────────────────────────────────────────────────────
def _create_job_record(job_id: str, menu_id: str, cafe_id: str,
                        s3_key: str, status: str) -> None:
    now = datetime.now(timezone.utc)
    jobs_table.put_item(Item={
        "jobId":     job_id,
        "menuId":    menu_id,
        "cafeId":    cafe_id,
        "s3Key":     s3_key,
        "status":    status,
        "createdAt": now.isoformat(),
        "updatedAt": now.isoformat(),
        "steps": {
            "ocr":      "IN_PROGRESS" if status == "OCR_IN_PROGRESS" else "PENDING",
            "allergen": "PENDING",
            "translate": "PENDING",
        },
        "expiresAt": int((now + timedelta(days=30)).timestamp()),
    })


def _update_job_status(job_id: str, status: str, metadata: dict) -> None:
    jobs_table.update_item(
        Key={"jobId": job_id},
        UpdateExpression="SET #s = :s, updatedAt = :u, metadata = :m, steps.ocr = :os",
        ExpressionAttributeNames={"#s": "status"},
        ExpressionAttributeValues={
            ":s": status,
            ":u": datetime.now(timezone.utc).isoformat(),
            ":m": metadata,
            ":os": "COMPLETE" if status == "OCR_COMPLETE" else "FAILED",
        },
    )


# ──────────────────────────────────────────────────────────────────────────────
def build_response(status_code: int, body: dict) -> dict:
    return {
        "statusCode": status_code,
        "headers": {
            "Content-Type":                "application/json",
            "Access-Control-Allow-Origin": "*",
            "Access-Control-Allow-Headers": "Content-Type,Authorization",
        },
        "body": json.dumps(body, default=str),
    }
