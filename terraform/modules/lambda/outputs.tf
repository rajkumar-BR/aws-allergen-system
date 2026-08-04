output "ocr_handler_arn" {
  description = "ARN of the OCR Lambda function"
  value       = aws_lambda_function.ocr_handler.arn
}

output "ocr_handler_name" {
  description = "Name of the OCR Lambda function"
  value       = aws_lambda_function.ocr_handler.function_name
}

output "allergen_handler_arn" {
  description = "ARN of the Allergen Lambda function"
  value       = aws_lambda_function.allergen_handler.arn
}

output "allergen_handler_name" {
  description = "Name of the Allergen Lambda function"
  value       = aws_lambda_function.allergen_handler.function_name
}

output "translate_handler_arn" {
  description = "ARN of the Translation Lambda function"
  value       = aws_lambda_function.translate_handler.arn
}

output "translate_handler_name" {
  description = "Name of the Translation Lambda function"
  value       = aws_lambda_function.translate_handler.function_name
}
