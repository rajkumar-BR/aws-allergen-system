################################################################################
# S3 Module
# Two buckets: raw menu uploads + PEAL compliance documents for Bedrock RAG
#
# DESTROY BEHAVIOUR
# -----------------
# Both buckets use force_destroy = true so `terraform destroy` succeeds even
# when files exist.  Versioning is enabled, so we also run a null_resource
# that empties ALL object versions and delete-markers via the AWS CLI before
# Terraform tries to remove the bucket.  Without this step, a versioned bucket
# with any content returns a BucketNotEmpty error regardless of force_destroy.
################################################################################

# ── Empty buckets before destroy (handles versioning) ─────────────────────────
resource "null_resource" "empty_menu_uploads_on_destroy" {
  # Re-run whenever the bucket name changes
  triggers = {
    bucket_name = "${var.project_name}-menu-uploads-${var.environment}-${var.account_id}"
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      echo "Emptying ALL versions from ${self.triggers.bucket_name}..."
      # Remove all current object versions
      aws s3api list-object-versions \
        --bucket "${self.triggers.bucket_name}" \
        --output json \
        --query '{Objects: Versions[].{Key:Key,VersionId:VersionId}}' \
        2>/dev/null | \
      python3 -c "
import sys, json, subprocess
data = json.load(sys.stdin)
objs = data.get('Objects') or []
if objs:
    payload = json.dumps({'Objects': objs, 'Quiet': True})
    subprocess.run(['aws','s3api','delete-objects',
                    '--bucket','${self.triggers.bucket_name}',
                    '--delete', payload], check=True)
    print(f'Deleted {len(objs)} object versions')
" || true

      # Remove all delete markers
      aws s3api list-object-versions \
        --bucket "${self.triggers.bucket_name}" \
        --output json \
        --query '{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}}' \
        2>/dev/null | \
      python3 -c "
import sys, json, subprocess
data = json.load(sys.stdin)
objs = data.get('Objects') or []
if objs:
    payload = json.dumps({'Objects': objs, 'Quiet': True})
    subprocess.run(['aws','s3api','delete-objects',
                    '--bucket','${self.triggers.bucket_name}',
                    '--delete', payload], check=True)
    print(f'Deleted {len(objs)} delete markers')
" || true
      echo "Bucket ${self.triggers.bucket_name} emptied."
    EOT
  }

  depends_on = [aws_s3_bucket.menu_uploads]
}

resource "null_resource" "empty_peal_documents_on_destroy" {
  triggers = {
    bucket_name = "${var.project_name}-peal-docs-${var.environment}-${var.account_id}"
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      echo "Emptying ALL versions from ${self.triggers.bucket_name}..."
      aws s3api list-object-versions \
        --bucket "${self.triggers.bucket_name}" \
        --output json \
        --query '{Objects: Versions[].{Key:Key,VersionId:VersionId}}' \
        2>/dev/null | \
      python3 -c "
import sys, json, subprocess
data = json.load(sys.stdin)
objs = data.get('Objects') or []
if objs:
    payload = json.dumps({'Objects': objs, 'Quiet': True})
    subprocess.run(['aws','s3api','delete-objects',
                    '--bucket','${self.triggers.bucket_name}',
                    '--delete', payload], check=True)
    print(f'Deleted {len(objs)} object versions')
" || true

      aws s3api list-object-versions \
        --bucket "${self.triggers.bucket_name}" \
        --output json \
        --query '{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}}' \
        2>/dev/null | \
      python3 -c "
import sys, json, subprocess
data = json.load(sys.stdin)
objs = data.get('Objects') or []
if objs:
    payload = json.dumps({'Objects': objs, 'Quiet': True})
    subprocess.run(['aws','s3api','delete-objects',
                    '--bucket','${self.triggers.bucket_name}',
                    '--delete', payload], check=True)
    print(f'Deleted {len(objs)} delete markers')
" || true
      echo "Bucket ${self.triggers.bucket_name} emptied."
    EOT
  }

  depends_on = [aws_s3_bucket.peal_documents]
}

# ── Menu Uploads Bucket ────────────────────────────────────────────────────────
resource "aws_s3_bucket" "menu_uploads" {
  bucket        = "${var.project_name}-menu-uploads-${var.environment}-${var.account_id}"
  force_destroy = true   # Always true — null_resource above empties versioned objects first

  tags = {
    Name        = "${var.project_name}-menu-uploads"
    Environment = var.environment
    Purpose     = "Raw menu PDFs and images uploaded by cafe staff"
  }
}

resource "aws_s3_bucket_versioning" "menu_uploads" {
  bucket = aws_s3_bucket.menu_uploads.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "menu_uploads" {
  bucket = aws_s3_bucket.menu_uploads.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "menu_uploads" {
  bucket                  = aws_s3_bucket.menu_uploads.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CORS for direct browser uploads
resource "aws_s3_bucket_cors_configuration" "menu_uploads" {
  bucket = aws_s3_bucket.menu_uploads.id

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["PUT", "POST", "GET"]
    allowed_origins = var.allowed_origins
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}

# Lifecycle: move processed files to cheaper storage after 90 days
resource "aws_s3_bucket_lifecycle_configuration" "menu_uploads" {
  bucket = aws_s3_bucket.menu_uploads.id

  rule {
    id     = "archive-processed-menus"
    status = "Enabled"

    # filter {} is required by AWS provider v5 — empty filter applies rule to all objects
    filter {}

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 365
      storage_class = "GLACIER"
    }
  }
}

# ── PEAL / Compliance Documents Bucket (for Bedrock Knowledge Base) ────────────
resource "aws_s3_bucket" "peal_documents" {
  bucket        = "${var.project_name}-peal-docs-${var.environment}-${var.account_id}"
  force_destroy = true   # null_resource above empties versions before destroy

  tags = {
    Name        = "${var.project_name}-peal-docs"
    Environment = var.environment
    Purpose     = "NZ PEAL FSANZ Standard 1.2.3 documents for Bedrock RAG"
  }
}

resource "aws_s3_bucket_versioning" "peal_documents" {
  bucket = aws_s3_bucket.peal_documents.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "peal_documents" {
  bucket = aws_s3_bucket.peal_documents.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "peal_documents" {
  bucket                  = aws_s3_bucket.peal_documents.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ── Upload sample PEAL document placeholder ────────────────────────────────────
resource "aws_s3_object" "peal_readme" {
  bucket       = aws_s3_bucket.peal_documents.id
  key          = "README.txt"
  content      = <<-EOT
    PEAL FSANZ Standard 1.2.3 Documents
    =====================================
    Upload NZ MPI PEAL compliance documents here.
    These are used by Bedrock Knowledge Base for RAG-based allergen compliance checks.

    Required documents:
    - FSANZ_Standard_1.2.3_Mandatory_Warning_Advisory_Statements.pdf
    - NZ_MPI_PEAL_Guidelines.pdf
    - Allergen_Declaration_Requirements.pdf

    Download from: https://www.foodstandards.gov.au/food-standards-code
  EOT
  content_type = "text/plain"
}
