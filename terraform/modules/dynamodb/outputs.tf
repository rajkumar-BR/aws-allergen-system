output "menus_table_name" {
  description = "Name of the menus DynamoDB table"
  value       = aws_dynamodb_table.menus.name
}

output "menus_table_arn" {
  description = "ARN of the menus DynamoDB table"
  value       = aws_dynamodb_table.menus.arn
}

output "menu_items_table_name" {
  description = "Name of the menu items DynamoDB table"
  value       = aws_dynamodb_table.menu_items.name
}

output "menu_items_table_arn" {
  description = "ARN of the menu items DynamoDB table"
  value       = aws_dynamodb_table.menu_items.arn
}

output "translations_table_name" {
  description = "Name of the translations cache DynamoDB table"
  value       = aws_dynamodb_table.translations.name
}

output "translations_table_arn" {
  description = "ARN of the translations DynamoDB table"
  value       = aws_dynamodb_table.translations.arn
}

output "processing_jobs_table_name" {
  description = "Name of the processing jobs DynamoDB table"
  value       = aws_dynamodb_table.processing_jobs.name
}

output "processing_jobs_table_arn" {
  description = "ARN of the processing jobs DynamoDB table"
  value       = aws_dynamodb_table.processing_jobs.arn
}
