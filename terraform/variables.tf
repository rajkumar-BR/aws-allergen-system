################################################################################
# Root Variables
# Students: copy terraform.tfvars.example → terraform.tfvars and fill in values
################################################################################

# ── Project ────────────────────────────────────────────────────────────────────
variable "project_name" {
  description = "Project name used as prefix for all AWS resources"
  type        = string
  default     = "allergen-system"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.project_name))
    error_message = "project_name must be 3-21 lowercase letters, numbers, or hyphens, starting with a letter."
  }
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

# ── AWS ────────────────────────────────────────────────────────────────────────
variable "aws_region" {
  description = "AWS region to deploy into (choose one with Bedrock Claude 3.5 support)"
  type        = string
  default     = "us-east-1"

  validation {
    condition = contains([
      "us-east-1", "us-west-2", "ap-southeast-1",
      "ap-southeast-2", "eu-west-1", "eu-central-1"
    ], var.aws_region)
    error_message = "Choose a region that supports Amazon Bedrock Claude 3.5."
  }
}

variable "aws_profile" {
  description = "AWS CLI profile to use for authentication (from ~/.aws/credentials)"
  type        = string
  default     = "personal"
}

# ── Networking ─────────────────────────────────────────────────────────────────
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones (2 minimum for HA)"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

# ── Cognito ────────────────────────────────────────────────────────────────────
variable "cognito_callback_urls" {
  description = "OAuth callback URLs — add your Amplify URL after first deploy"
  type        = list(string)
  default     = ["http://localhost:3000/callback"]
}

variable "cognito_logout_urls" {
  description = "OAuth logout URLs"
  type        = list(string)
  default     = ["http://localhost:3000"]
}

# ── S3 ─────────────────────────────────────────────────────────────────────────
variable "amplify_allowed_origins" {
  description = "CORS allowed origins for S3 direct upload (add Amplify URL after first deploy)"
  type        = list(string)
  default     = ["http://localhost:3000"]
}

# ── GitHub / Amplify ───────────────────────────────────────────────────────────
variable "github_repository" {
  description = "GitHub repository URL for Amplify to pull from"
  type        = string
  # Example: "https://github.com/your-org/aws-allergen-system"
}

variable "github_access_token" {
  description = "GitHub Personal Access Token (PAT) with repo scope — store in .tfvars, never commit"
  type        = string
  sensitive   = true
}

variable "custom_domain" {
  description = "Optional custom domain (e.g., menu.thekiwicafe.co.nz). Leave empty for amplifyapp.com URL."
  type        = string
  default     = ""
}

variable "enable_knowledge_base" {
  description = "Deploy OpenSearch Serverless + Bedrock Knowledge Base for PEAL RAG compliance. Adds ~$3/day cost. Set false to skip — allergen extraction still works without it."
  type        = bool
  default     = false
}
