variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "github_repository" {
  description = "GitHub repository URL (e.g., https://github.com/org/repo)"
  type        = string
}

variable "github_access_token" {
  description = "GitHub personal access token for Amplify to pull the repo"
  type        = string
  sensitive   = true
}

variable "amplify_role_arn" {
  description = "IAM role ARN for Amplify service"
  type        = string
}

variable "api_gateway_endpoint" {
  description = "Base URL of the API Gateway stage"
  type        = string
}

variable "cognito_user_pool_id" {
  description = "Cognito User Pool ID"
  type        = string
}

variable "cognito_user_pool_client_id" {
  description = "Cognito User Pool Client ID"
  type        = string
}

variable "cognito_identity_pool_id" {
  description = "Cognito Identity Pool ID"
  type        = string
}

variable "menu_uploads_bucket_name" {
  description = "S3 bucket name for direct menu uploads"
  type        = string
}

variable "custom_domain" {
  description = "Optional custom domain (e.g., menu.thekiwicafe.co.nz). Leave empty to use amplifyapp.com URL."
  type        = string
  default     = ""
}
