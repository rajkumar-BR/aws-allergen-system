variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "account_id" {
  description = "AWS account ID for unique bucket naming"
  type        = string
}

variable "allowed_origins" {
  description = "Allowed origins for S3 CORS (Amplify URLs)"
  type        = list(string)
  default     = ["http://localhost:3000"]
}
