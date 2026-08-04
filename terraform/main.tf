################################################################################
# Root Terraform Configuration
# AI-Powered Allergen Compliance & Menu Translation System
# Wires all modules together
################################################################################

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.40"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }

  # Uncomment to store state in S3 (recommended for teams)
  # backend "s3" {
  #   bucket         = "your-terraform-state-bucket"
  #   key            = "allergen-system/terraform.tfstate"
  #   region         = "us-east-1"
  #   encrypt        = true
  #   dynamodb_table = "terraform-state-lock"
  # }
}

provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Team        = "AUT-AWS-Workshop"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
}

# ── 1. VPC ─────────────────────────────────────────────────────────────────────
module "vpc" {
  source = "./modules/vpc"

  project_name       = var.project_name
  environment        = var.environment
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones
}

# ── 2. S3 Buckets ──────────────────────────────────────────────────────────────
module "s3" {
  source = "./modules/s3"

  project_name    = var.project_name
  environment     = var.environment
  account_id      = local.account_id
  allowed_origins = var.amplify_allowed_origins
}

# ── 3. DynamoDB Tables ─────────────────────────────────────────────────────────
module "dynamodb" {
  source = "./modules/dynamodb"

  project_name = var.project_name
  environment  = var.environment
}

# ── 4. Cognito Auth ────────────────────────────────────────────────────────────
module "cognito" {
  source = "./modules/cognito"

  project_name  = var.project_name
  environment   = var.environment
  callback_urls = var.cognito_callback_urls
  logout_urls   = var.cognito_logout_urls
}

# ── 5. IAM Roles ───────────────────────────────────────────────────────────────
module "iam" {
  source = "./modules/iam"

  project_name              = var.project_name
  environment               = var.environment
  menu_uploads_bucket_arn   = module.s3.menu_uploads_bucket_arn
  peal_documents_bucket_arn = module.s3.peal_documents_bucket_arn
  menus_table_arn           = module.dynamodb.menus_table_arn
  menu_items_table_arn      = module.dynamodb.menu_items_table_arn
  translations_table_arn    = module.dynamodb.translations_table_arn
  processing_jobs_table_arn = module.dynamodb.processing_jobs_table_arn
}

# ── 6. Bedrock Knowledge Base ──────────────────────────────────────────────────
module "bedrock" {
  source = "./modules/bedrock"

  project_name               = var.project_name
  environment                = var.environment
  aws_region                 = local.region
  account_id                 = local.account_id
  aws_profile                = var.aws_profile
  enable_knowledge_base      = var.enable_knowledge_base
  peal_documents_bucket_arn  = module.s3.peal_documents_bucket_arn
  peal_documents_bucket_name = module.s3.peal_documents_bucket_name
}

# ── 7. Lambda Functions ────────────────────────────────────────────────────────
module "lambda" {
  source = "./modules/lambda"

  project_name             = var.project_name
  environment              = var.environment
  private_subnet_ids       = module.vpc.private_subnet_ids
  lambda_security_group_id = module.vpc.lambda_security_group_id

  # IAM
  ocr_lambda_role_arn       = module.iam.ocr_lambda_role_arn
  allergen_lambda_role_arn  = module.iam.allergen_lambda_role_arn
  translate_lambda_role_arn = module.iam.translate_lambda_role_arn

  # S3
  menu_uploads_bucket_name   = module.s3.menu_uploads_bucket_name
  menu_uploads_bucket_arn    = module.s3.menu_uploads_bucket_arn
  peal_documents_bucket_name = module.s3.peal_documents_bucket_name

  # DynamoDB
  menus_table_name           = module.dynamodb.menus_table_name
  menu_items_table_name      = module.dynamodb.menu_items_table_name
  translations_table_name    = module.dynamodb.translations_table_name
  processing_jobs_table_name = module.dynamodb.processing_jobs_table_name

  # Bedrock
  bedrock_knowledge_base_id = module.bedrock.knowledge_base_id

  depends_on = [module.bedrock]
}

# ── 8. API Gateway ─────────────────────────────────────────────────────────────
module "api_gateway" {
  source = "./modules/api_gateway"

  project_name          = var.project_name
  environment           = var.environment
  cognito_user_pool_arn = module.cognito.user_pool_arn

  ocr_lambda_invoke_arn       = module.lambda.ocr_handler_arn
  allergen_lambda_invoke_arn  = module.lambda.allergen_handler_arn
  translate_lambda_invoke_arn = module.lambda.translate_handler_arn

  ocr_lambda_name       = module.lambda.ocr_handler_name
  allergen_lambda_name  = module.lambda.allergen_handler_name
  translate_lambda_name = module.lambda.translate_handler_name

  depends_on = [module.lambda]
}

# ── 9. Amplify Frontend ────────────────────────────────────────────────────────
module "amplify" {
  source = "./modules/amplify"

  project_name        = var.project_name
  environment         = var.environment
  aws_region          = local.region
  github_repository   = var.github_repository
  github_access_token = var.github_access_token
  amplify_role_arn    = module.iam.amplify_role_arn

  api_gateway_endpoint        = module.api_gateway.api_endpoint
  cognito_user_pool_id        = module.cognito.user_pool_id
  cognito_user_pool_client_id = module.cognito.user_pool_client_id
  cognito_identity_pool_id    = module.cognito.identity_pool_id
  menu_uploads_bucket_name    = module.s3.menu_uploads_bucket_name
  custom_domain               = var.custom_domain

  depends_on = [module.api_gateway, module.cognito]
}
