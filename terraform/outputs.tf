################################################################################
# Root Outputs
# Printed after `terraform apply` — shows all URLs and IDs students need
################################################################################

output "amplify_app_url" {
  description = "Live HTTPS URL for the deployed application — share this with cafe operators"
  value       = module.amplify.app_url
}

output "amplify_dev_url" {
  description = "Dev branch URL for testing changes before merging to main"
  value       = module.amplify.dev_url
}

output "api_gateway_endpoint" {
  description = "API Gateway base URL — used by the React app"
  value       = module.api_gateway.api_endpoint
}

output "cognito_user_pool_id" {
  description = "Cognito User Pool ID — needed for AWS CLI user management"
  value       = module.cognito.user_pool_id
}

output "cognito_user_pool_client_id" {
  description = "Cognito App Client ID — used in the React app config"
  value       = module.cognito.user_pool_client_id
}

output "cognito_hosted_ui_url" {
  description = "Cognito hosted login page URL"
  value       = "https://${module.cognito.cognito_domain}/login?client_id=${module.cognito.user_pool_client_id}&response_type=code&redirect_uri=${var.cognito_callback_urls[0]}"
}

output "menu_uploads_bucket" {
  description = "S3 bucket name for menu file uploads"
  value       = module.s3.menu_uploads_bucket_name
}

output "peal_documents_bucket" {
  description = "S3 bucket name — upload NZ PEAL/FSANZ documents here for the RAG knowledge base"
  value       = module.s3.peal_documents_bucket_name
}

output "bedrock_knowledge_base_id" {
  description = "Bedrock Knowledge Base ID — used by allergen Lambda"
  value       = module.bedrock.knowledge_base_id
}

output "lambda_functions" {
  description = "Names of the three pipeline Lambda functions"
  value = {
    ocr       = module.lambda.ocr_handler_name
    allergen  = module.lambda.allergen_handler_name
    translate = module.lambda.translate_handler_name
  }
}

output "dynamodb_tables" {
  description = "DynamoDB table names"
  value = {
    menus           = module.dynamodb.menus_table_name
    menu_items      = module.dynamodb.menu_items_table_name
    translations    = module.dynamodb.translations_table_name
    processing_jobs = module.dynamodb.processing_jobs_table_name
  }
}

output "next_steps" {
  description = "Post-deployment instructions"
  value       = <<-EOT
    ╔══════════════════════════════════════════════════════════╗
    ║          Deployment Complete — Next Steps                ║
    ╠══════════════════════════════════════════════════════════╣
    ║ 1. Open your app: ${module.amplify.app_url}
    ║ 2. Upload PEAL docs to S3: ${module.s3.peal_documents_bucket_name}
    ║ 3. Sync Bedrock KB: run sync_knowledge_base.sh
    ║ 4. Create first user: see README.md § Creating Users
    ║ 5. Update Cognito callback URLs with the Amplify URL
    ╚══════════════════════════════════════════════════════════╝
  EOT
}
