################################################################################
# Lambda Module
# Three functions: OCR → Allergen Extraction → Translation pipeline
################################################################################

locals {
  lambda_runtime = "python3.12"
  lambda_timeout = 300 # 5 minutes — Textract + Bedrock can be slow
  lambda_memory  = 512 # MB
}

# ── ZIP the Lambda source code ─────────────────────────────────────────────────
data "archive_file" "ocr_handler" {
  type        = "zip"
  source_dir  = "${path.root}/../backend/lambdas/ocr_handler"
  output_path = "${path.module}/builds/ocr_handler.zip"
}

data "archive_file" "allergen_handler" {
  type        = "zip"
  source_dir  = "${path.root}/../backend/lambdas/allergen_handler"
  output_path = "${path.module}/builds/allergen_handler.zip"
}

data "archive_file" "translate_handler" {
  type        = "zip"
  source_dir  = "${path.root}/../backend/lambdas/translate_handler"
  output_path = "${path.module}/builds/translate_handler.zip"
}

# ── CloudWatch Log Groups ──────────────────────────────────────────────────────
resource "aws_cloudwatch_log_group" "ocr" {
  name              = "/aws/lambda/${var.project_name}-ocr-${var.environment}"
  retention_in_days = 14
  tags = { Environment = var.environment }
}

resource "aws_cloudwatch_log_group" "allergen" {
  name              = "/aws/lambda/${var.project_name}-allergen-${var.environment}"
  retention_in_days = 14
  tags = { Environment = var.environment }
}

resource "aws_cloudwatch_log_group" "translate" {
  name              = "/aws/lambda/${var.project_name}-translate-${var.environment}"
  retention_in_days = 14
  tags = { Environment = var.environment }
}

# ── Step 1: OCR Lambda (AWS Textract) ─────────────────────────────────────────
resource "aws_lambda_function" "ocr_handler" {
  function_name    = "${var.project_name}-ocr-handler-${var.environment}"
  description      = "Step 1: Extracts text from uploaded menu PDFs/images using AWS Textract"
  filename         = data.archive_file.ocr_handler.output_path
  source_code_hash = data.archive_file.ocr_handler.output_base64sha256
  role             = var.ocr_lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = local.lambda_runtime
  timeout          = local.lambda_timeout
  memory_size      = local.lambda_memory

  environment {
    variables = {
      ENVIRONMENT              = var.environment
      MENU_UPLOADS_BUCKET      = var.menu_uploads_bucket_name
      PROCESSING_JOBS_TABLE    = var.processing_jobs_table_name
      MENUS_TABLE              = var.menus_table_name
      ALLERGEN_LAMBDA_ARN      = aws_lambda_function.allergen_handler.arn
      LOG_LEVEL                = var.environment == "prod" ? "WARNING" : "DEBUG"
    }
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [var.lambda_security_group_id]
  }

  depends_on = [aws_cloudwatch_log_group.ocr]

  tags = {
    Name        = "${var.project_name}-ocr-handler"
    Environment = var.environment
    Step        = "1-OCR"
  }
}

# ── Step 2: Allergen Extraction Lambda (Bedrock Claude 3.5) ───────────────────
resource "aws_lambda_function" "allergen_handler" {
  function_name    = "${var.project_name}-allergen-handler-${var.environment}"
  description      = "Step 2: Identifies allergens using Bedrock Claude 3.5 + NZ PEAL RAG"
  filename         = data.archive_file.allergen_handler.output_path
  source_code_hash = data.archive_file.allergen_handler.output_base64sha256
  role             = var.allergen_lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = local.lambda_runtime
  timeout          = local.lambda_timeout
  memory_size      = local.lambda_memory

  environment {
    variables = {
      ENVIRONMENT              = var.environment
      MENU_ITEMS_TABLE         = var.menu_items_table_name
      PROCESSING_JOBS_TABLE    = var.processing_jobs_table_name
      PEAL_DOCUMENTS_BUCKET    = var.peal_documents_bucket_name
      BEDROCK_MODEL_ID         = "anthropic.claude-sonnet-4-5-20250929-v1:0"
      BEDROCK_KNOWLEDGE_BASE_ID = var.bedrock_knowledge_base_id
      TRANSLATE_LAMBDA_ARN     = aws_lambda_function.translate_handler.arn
      LOG_LEVEL                = var.environment == "prod" ? "WARNING" : "DEBUG"
    }
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [var.lambda_security_group_id]
  }

  depends_on = [aws_cloudwatch_log_group.allergen]

  tags = {
    Name        = "${var.project_name}-allergen-handler"
    Environment = var.environment
    Step        = "2-Allergen"
  }
}

# ── Step 3: Translation Lambda (Bedrock) ──────────────────────────────────────
resource "aws_lambda_function" "translate_handler" {
  function_name    = "${var.project_name}-translate-handler-${var.environment}"
  description      = "Step 3: Translates menu content into ES/DE/JA/ZH using Bedrock"
  filename         = data.archive_file.translate_handler.output_path
  source_code_hash = data.archive_file.translate_handler.output_base64sha256
  role             = var.translate_lambda_role_arn
  handler          = "handler.lambda_handler"
  runtime          = local.lambda_runtime
  timeout          = local.lambda_timeout
  memory_size      = local.lambda_memory

  environment {
    variables = {
      ENVIRONMENT           = var.environment
      MENU_ITEMS_TABLE      = var.menu_items_table_name
      TRANSLATIONS_TABLE    = var.translations_table_name
      PROCESSING_JOBS_TABLE = var.processing_jobs_table_name
      BEDROCK_MODEL_ID      = "anthropic.claude-sonnet-4-5-20250929-v1:0"
      TARGET_LANGUAGES      = "es,de,ja,zh"
      LOG_LEVEL             = var.environment == "prod" ? "WARNING" : "DEBUG"
    }
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [var.lambda_security_group_id]
  }

  depends_on = [aws_cloudwatch_log_group.translate]

  tags = {
    Name        = "${var.project_name}-translate-handler"
    Environment = var.environment
    Step        = "3-Translation"
  }
}

# ── Allow Lambda to invoke downstream Lambda ───────────────────────────────────
resource "aws_lambda_permission" "ocr_invoke_allergen" {
  statement_id  = "AllowOCRInvokeAllergen"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.allergen_handler.function_name
  principal     = "lambda.amazonaws.com"
  source_arn    = aws_lambda_function.ocr_handler.arn
}

resource "aws_lambda_permission" "allergen_invoke_translate" {
  statement_id  = "AllowAllergenInvokeTranslate"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.translate_handler.function_name
  principal     = "lambda.amazonaws.com"
  source_arn    = aws_lambda_function.allergen_handler.arn
}

# ── S3 trigger: auto-start pipeline when file uploaded ────────────────────────
resource "aws_lambda_permission" "s3_trigger_ocr" {
  statement_id  = "AllowS3TriggerOCR"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.ocr_handler.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = var.menu_uploads_bucket_arn
}

resource "aws_s3_bucket_notification" "menu_upload_trigger" {
  bucket = var.menu_uploads_bucket_name

  lambda_function {
    lambda_function_arn = aws_lambda_function.ocr_handler.arn
    events              = ["s3:ObjectCreated:*"]
    filter_prefix       = "uploads/"
    filter_suffix       = "" # Accepts PDF, JPG, PNG
  }

  depends_on = [aws_lambda_permission.s3_trigger_ocr]
}

# ── Build directory for ZIP files ─────────────────────────────────────────────
resource "null_resource" "create_build_dir" {
  provisioner "local-exec" {
    command = "mkdir -p ${path.module}/builds"
  }
}
