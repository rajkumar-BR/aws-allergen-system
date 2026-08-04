#!/bin/bash
# =============================================================================
# destroy.sh
# Safely tears down ALL AWS resources created by this project.
#
# What this does (in order):
#   1. Empties both S3 buckets (all versions + delete markers)
#   2. Runs terraform destroy
#
# The null_resource in s3/main.tf also empties buckets during `terraform destroy`,
# but this script is a safety net if you prefer to pre-clean manually.
#
# Usage:
#   chmod +x scripts/destroy.sh
#   ./scripts/destroy.sh
# =============================================================================

set -euo pipefail

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║            ALLERGEN SYSTEM — FULL TEARDOWN              ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""
echo "This will PERMANENTLY DELETE all AWS resources."
read -rp "Are you sure? Type 'yes' to continue: " CONFIRM

if [[ "$CONFIRM" != "yes" ]]; then
  echo "Aborted."
  exit 0
fi

# ── Read bucket names from Terraform outputs ──────────────────────────────────
cd terraform

echo ""
echo "Reading Terraform outputs..."
MENU_BUCKET=$(terraform output -raw menu_uploads_bucket    2>/dev/null || echo "")
PEAL_BUCKET=$(terraform output -raw peal_documents_bucket  2>/dev/null || echo "")

# ── Helper: empty a versioned S3 bucket ───────────────────────────────────────
empty_versioned_bucket() {
  local BUCKET="$1"
  if [[ -z "$BUCKET" ]]; then return; fi

  echo ""
  echo "Emptying bucket: $BUCKET"

  # Check bucket exists
  if ! aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
    echo "  Bucket does not exist — skipping."
    return
  fi

  # Delete all object versions
  VERSIONS=$(aws s3api list-object-versions \
    --bucket "$BUCKET" \
    --query 'Versions[].{Key:Key,VersionId:VersionId}' \
    --output json 2>/dev/null || echo "[]")

  if [[ "$VERSIONS" != "[]" && "$VERSIONS" != "null" && -n "$VERSIONS" ]]; then
    PAYLOAD=$(python3 -c "
import sys, json
objs = json.loads('$VERSIONS'.replace(\"'\", '\"'))
print(json.dumps({'Objects': objs, 'Quiet': True}))
" 2>/dev/null || echo "")

    if [[ -n "$PAYLOAD" ]]; then
      COUNT=$(echo "$VERSIONS" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))" 2>/dev/null || echo "?")
      echo "  Deleting $COUNT object versions..."
      aws s3api delete-objects --bucket "$BUCKET" --delete "$PAYLOAD" > /dev/null
    fi
  fi

  # Delete all delete markers
  MARKERS=$(aws s3api list-object-versions \
    --bucket "$BUCKET" \
    --query 'DeleteMarkers[].{Key:Key,VersionId:VersionId}' \
    --output json 2>/dev/null || echo "[]")

  if [[ "$MARKERS" != "[]" && "$MARKERS" != "null" && -n "$MARKERS" ]]; then
    PAYLOAD=$(python3 -c "
import sys, json
objs = json.loads('$MARKERS'.replace(\"'\", '\"'))
print(json.dumps({'Objects': objs, 'Quiet': True}))
" 2>/dev/null || echo "")

    if [[ -n "$PAYLOAD" ]]; then
      COUNT=$(echo "$MARKERS" | python3 -c "import sys,json; print(len(json.load(sys.stdin)))" 2>/dev/null || echo "?")
      echo "  Deleting $COUNT delete markers..."
      aws s3api delete-objects --bucket "$BUCKET" --delete "$PAYLOAD" > /dev/null
    fi
  fi

  echo "  ✅ Bucket $BUCKET is empty."
}

# ── 1. Empty both buckets ─────────────────────────────────────────────────────
empty_versioned_bucket "$MENU_BUCKET"
empty_versioned_bucket "$PEAL_BUCKET"

# ── 2. Run Terraform destroy ──────────────────────────────────────────────────
echo ""
echo "Running terraform destroy..."
terraform destroy -auto-approve

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║  ✅ All AWS resources have been deleted successfully.    ║"
echo "║     No further charges will be incurred.                ║"
echo "╚══════════════════════════════════════════════════════════╝"
