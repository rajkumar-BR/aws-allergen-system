output "menu_uploads_bucket_name" {
  description = "Name of the menu uploads S3 bucket"
  value       = aws_s3_bucket.menu_uploads.bucket
}

output "menu_uploads_bucket_arn" {
  description = "ARN of the menu uploads S3 bucket"
  value       = aws_s3_bucket.menu_uploads.arn
}

output "peal_documents_bucket_name" {
  description = "Name of the PEAL documents S3 bucket"
  value       = aws_s3_bucket.peal_documents.bucket
}

output "peal_documents_bucket_arn" {
  description = "ARN of the PEAL documents S3 bucket"
  value       = aws_s3_bucket.peal_documents.arn
}
