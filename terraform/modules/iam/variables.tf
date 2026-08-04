variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "menu_uploads_bucket_arn" {
  description = "ARN of the menu uploads S3 bucket"
  type        = string
}

variable "peal_documents_bucket_arn" {
  description = "ARN of the PEAL documents S3 bucket"
  type        = string
}

variable "menus_table_arn" {
  description = "ARN of the menus DynamoDB table"
  type        = string
}

variable "menu_items_table_arn" {
  description = "ARN of the menu items DynamoDB table"
  type        = string
}

variable "translations_table_arn" {
  description = "ARN of the translations DynamoDB table"
  type        = string
}

variable "processing_jobs_table_arn" {
  description = "ARN of the processing jobs DynamoDB table"
  type        = string
}
