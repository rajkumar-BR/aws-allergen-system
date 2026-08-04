variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs for Lambda VPC config"
  type        = list(string)
}

variable "lambda_security_group_id" {
  description = "Security group ID for Lambda functions"
  type        = string
}

# IAM Roles
variable "ocr_lambda_role_arn" {
  description = "IAM role ARN for OCR Lambda"
  type        = string
}

variable "allergen_lambda_role_arn" {
  description = "IAM role ARN for Allergen Lambda"
  type        = string
}

variable "translate_lambda_role_arn" {
  description = "IAM role ARN for Translation Lambda"
  type        = string
}

# S3
variable "menu_uploads_bucket_name" {
  description = "Name of the menu uploads S3 bucket"
  type        = string
}

variable "menu_uploads_bucket_arn" {
  description = "ARN of the menu uploads S3 bucket"
  type        = string
}

variable "peal_documents_bucket_name" {
  description = "Name of the PEAL documents S3 bucket"
  type        = string
}

# DynamoDB
variable "menus_table_name" {
  description = "Name of the menus DynamoDB table"
  type        = string
}

variable "menu_items_table_name" {
  description = "Name of the menu items DynamoDB table"
  type        = string
}

variable "translations_table_name" {
  description = "Name of the translations DynamoDB table"
  type        = string
}

variable "processing_jobs_table_name" {
  description = "Name of the processing jobs DynamoDB table"
  type        = string
}

# Bedrock
variable "bedrock_knowledge_base_id" {
  description = "Bedrock Knowledge Base ID for NZ PEAL RAG"
  type        = string
  default     = "" # Set after KB is created
}
