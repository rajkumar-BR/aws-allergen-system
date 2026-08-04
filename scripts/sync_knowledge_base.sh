#!/bin/bash
# =============================================================================
# sync_knowledge_base.sh
# Triggers a Bedrock Knowledge Base ingestion job to index PEAL documents.
# Run this after uploading new PEAL/FSANZ documents to S3.
#
# Usage:
#   chmod +x scripts/sync_knowledge_base.sh
#   ./scripts/sync_knowledge_base.sh
# =============================================================================

set -euo pipefail

# ── Read outputs from Terraform ───────────────────────────────────────────────
echo "Reading Terraform outputs..."
KNOWLEDGE_BASE_ID=$(terraform -chdir=terraform output -raw bedrock_knowledge_base_id 2>/dev/null || echo "")
PEAL_BUCKET=$(terraform -chdir=terraform output -raw peal_documents_bucket 2>/dev/null || echo "")

if [[ -z "$KNOWLEDGE_BASE_ID" ]]; then
  echo "❌ Could not read bedrock_knowledge_base_id from Terraform outputs."
  echo "   Make sure you have run: terraform apply"
  exit 1
fi

echo "Knowledge Base ID : $KNOWLEDGE_BASE_ID"
echo "PEAL Documents Bucket: $PEAL_BUCKET"

# ── Check documents are in S3 ─────────────────────────────────────────────────
echo ""
echo "Documents in S3 bucket:"
aws s3 ls "s3://${PEAL_BUCKET}/" --recursive

# ── Start ingestion job ───────────────────────────────────────────────────────
echo ""
echo "Starting Bedrock Knowledge Base ingestion..."
JOB_ID=$(aws bedrock-agent start-ingestion-job \
  --knowledge-base-id "$KNOWLEDGE_BASE_ID" \
  --data-source-id "$(aws bedrock-agent list-data-sources \
    --knowledge-base-id "$KNOWLEDGE_BASE_ID" \
    --query 'dataSourceSummaries[0].dataSourceId' \
    --output text)" \
  --query 'ingestionJob.ingestionJobId' \
  --output text)

echo "Ingestion Job ID: $JOB_ID"

# ── Poll until complete ───────────────────────────────────────────────────────
echo "Waiting for ingestion to complete..."
while true; do
  STATUS=$(aws bedrock-agent get-ingestion-job \
    --knowledge-base-id "$KNOWLEDGE_BASE_ID" \
    --ingestion-job-id "$JOB_ID" \
    --query 'ingestionJob.status' \
    --output text)

  echo "  Status: $STATUS"

  if [[ "$STATUS" == "COMPLETE" ]]; then
    echo "✅ Knowledge Base sync complete!"
    break
  elif [[ "$STATUS" == "FAILED" ]]; then
    echo "❌ Ingestion job failed. Check CloudWatch logs."
    exit 1
  fi

  sleep 10
done
