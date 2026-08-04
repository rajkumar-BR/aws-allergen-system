output "knowledge_base_id" {
  description = "ID of the Bedrock Knowledge Base (empty string if enable_knowledge_base = false)"
  value       = var.enable_knowledge_base ? aws_bedrockagent_knowledge_base.peal[0].id : ""
}

output "knowledge_base_arn" {
  description = "ARN of the Bedrock Knowledge Base (empty string if not enabled)"
  value       = var.enable_knowledge_base ? aws_bedrockagent_knowledge_base.peal[0].arn : ""
}
