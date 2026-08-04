variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)"
  type        = string
}

variable "cognito_user_pool_arn" {
  description = "ARN of the Cognito User Pool for the API authorizer"
  type        = string
}

# Lambda ARNs — pass plain function ARNs, the module builds the invocation URI internally
variable "ocr_lambda_invoke_arn" {
  description = "Plain ARN of the OCR Lambda function (module builds the API Gateway invocation URI)"
  type        = string
}

variable "allergen_lambda_invoke_arn" {
  description = "Plain ARN of the Allergen Lambda function"
  type        = string
}

variable "translate_lambda_invoke_arn" {
  description = "Plain ARN of the Translation Lambda function"
  type        = string
}

# Lambda function names (for permissions)
variable "ocr_lambda_name" {
  description = "Name of the OCR Lambda function"
  type        = string
}

variable "allergen_lambda_name" {
  description = "Name of the Allergen Lambda function"
  type        = string
}

variable "translate_lambda_name" {
  description = "Name of the Translation Lambda function"
  type        = string
}
