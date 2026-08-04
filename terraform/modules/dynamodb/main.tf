################################################################################
# DynamoDB Module
# Tables: menus, menu_items, translations, allergen_metadata
################################################################################

# ── Menus Table (parent records per weekly upload) ────────────────────────────
resource "aws_dynamodb_table" "menus" {
  name         = "${var.project_name}-menus-${var.environment}"
  billing_mode = "PAY_PER_REQUEST" # Serverless pricing
  hash_key     = "menuId"

  attribute {
    name = "menuId"
    type = "S"
  }

  attribute {
    name = "cafeId"
    type = "S"
  }

  attribute {
    name = "uploadDate"
    type = "S"
  }

  # GSI: query menus by cafe
  global_secondary_index {
    name            = "CafeIdIndex"
    hash_key        = "cafeId"
    range_key       = "uploadDate"
    projection_type = "ALL"
  }

  # TTL: auto-expire old menus after 1 year
  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  point_in_time_recovery {
    enabled = var.environment == "prod"
  }

  tags = {
    Name        = "${var.project_name}-menus"
    Environment = var.environment
    Project     = var.project_name
  }
}

# ── Menu Items Table (individual dishes with allergens + translations) ─────────
resource "aws_dynamodb_table" "menu_items" {
  name         = "${var.project_name}-menu-items-${var.environment}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "menuId"
  range_key    = "itemId"

  attribute {
    name = "menuId"
    type = "S"
  }

  attribute {
    name = "itemId"
    type = "S"
  }

  attribute {
    name = "cafeId"
    type = "S"
  }

  attribute {
    name = "processingStatus"
    type = "S"
  }

  # GSI: query items by cafe
  global_secondary_index {
    name            = "CafeItemsIndex"
    hash_key        = "cafeId"
    range_key       = "processingStatus"
    projection_type = "ALL"
  }

  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  point_in_time_recovery {
    enabled = var.environment == "prod"
  }

  tags = {
    Name        = "${var.project_name}-menu-items"
    Environment = var.environment
    Project     = var.project_name
  }
}

# ── Translations Cache Table ───────────────────────────────────────────────────
resource "aws_dynamodb_table" "translations" {
  name         = "${var.project_name}-translations-${var.environment}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "sourceHash"
  range_key    = "targetLanguage"

  attribute {
    name = "sourceHash"
    type = "S"
  }

  attribute {
    name = "targetLanguage"
    type = "S"
  }

  # Cache translations for 30 days to reduce Bedrock API calls
  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  tags = {
    Name        = "${var.project_name}-translations"
    Environment = var.environment
    Project     = var.project_name
    Purpose     = "Cache Bedrock translation results"
  }
}

# ── Processing Jobs Table (track async pipeline status) ───────────────────────
resource "aws_dynamodb_table" "processing_jobs" {
  name         = "${var.project_name}-processing-jobs-${var.environment}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "jobId"

  attribute {
    name = "jobId"
    type = "S"
  }

  attribute {
    name = "cafeId"
    type = "S"
  }

  attribute {
    name = "createdAt"
    type = "S"
  }

  global_secondary_index {
    name            = "CafeJobsIndex"
    hash_key        = "cafeId"
    range_key       = "createdAt"
    projection_type = "ALL"
  }

  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  tags = {
    Name        = "${var.project_name}-processing-jobs"
    Environment = var.environment
    Project     = var.project_name
    Purpose     = "Track OCR/Allergen/Translation pipeline status"
  }
}
