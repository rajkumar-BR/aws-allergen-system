output "app_id" {
  description = "Amplify App ID"
  value       = aws_amplify_app.main.id
}

output "app_url" {
  description = "Default Amplify HTTPS URL for the main branch"
  value       = "https://${aws_amplify_branch.main.branch_name}.${aws_amplify_app.main.id}.amplifyapp.com"
}

output "dev_url" {
  description = "Amplify HTTPS URL for the dev branch"
  value       = "https://${aws_amplify_branch.dev.branch_name}.${aws_amplify_app.main.id}.amplifyapp.com"
}

output "amplify_default_domain" {
  description = "Amplify default domain"
  value       = aws_amplify_app.main.default_domain
}
