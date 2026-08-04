output "ocr_lambda_role_arn" {
  description = "ARN of the OCR Lambda IAM role"
  value       = aws_iam_role.ocr_lambda.arn
}

output "allergen_lambda_role_arn" {
  description = "ARN of the Allergen Lambda IAM role"
  value       = aws_iam_role.allergen_lambda.arn
}

output "translate_lambda_role_arn" {
  description = "ARN of the Translation Lambda IAM role"
  value       = aws_iam_role.translate_lambda.arn
}

output "amplify_role_arn" {
  description = "ARN of the Amplify service IAM role"
  value       = aws_iam_role.amplify.arn
}
