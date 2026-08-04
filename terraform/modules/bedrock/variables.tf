variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "aws_region" {
  description = "AWS region where resources are deployed"
  type        = string
}

variable "account_id" {
  description = "AWS account ID"
  type        = string
}

variable "aws_profile" {
  description = "AWS CLI profile used when running local-exec provisioners"
  type        = string
  default     = "personal"
}

variable "enable_knowledge_base" {
  description = "Set to true to deploy OpenSearch Serverless + Bedrock Knowledge Base for PEAL RAG compliance checking. False skips it — allergen extraction still works, PEAL cross-check is skipped."
  type        = bool
  default     = false
}

variable "peal_documents_bucket_arn" {
  description = "ARN of the S3 bucket containing NZ PEAL compliance documents"
  type        = string
}

variable "peal_documents_bucket_name" {
  description = "Name of the S3 bucket containing NZ PEAL compliance documents"
  type        = string
}
