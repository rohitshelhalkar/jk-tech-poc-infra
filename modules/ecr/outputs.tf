# Outputs for ECR Module

output "repository_arn" {
  description = "ECR repository ARN"
  value       = aws_ecr_repository.main.arn
}

output "repository_name" {
  description = "ECR repository name"
  value       = aws_ecr_repository.main.name
}

output "repository_url" {
  description = "ECR repository URL"
  value       = aws_ecr_repository.main.repository_url
}

output "registry_id" {
  description = "ECR registry ID"
  value       = aws_ecr_repository.main.registry_id
}

output "kms_key_id" {
  description = "KMS key ID for ECR encryption"
  value       = var.encryption_type == "KMS" ? aws_kms_key.ecr[0].key_id : null
}

output "kms_key_arn" {
  description = "KMS key ARN for ECR encryption"
  value       = var.encryption_type == "KMS" ? aws_kms_key.ecr[0].arn : null
}

output "codebuild_role_arn" {
  description = "CodeBuild IAM role ARN for ECR access"
  value       = var.create_codebuild_role ? aws_iam_role.ecr_codebuild[0].arn : null
}

output "codebuild_role_name" {
  description = "CodeBuild IAM role name for ECR access"
  value       = var.create_codebuild_role ? aws_iam_role.ecr_codebuild[0].name : null
}

output "push_event_rule_arn" {
  description = "EventBridge rule ARN for ECR push events"
  value       = var.enable_push_notifications ? aws_cloudwatch_event_rule.ecr_push[0].arn : null
}

output "docker_login_command" {
  description = "Docker login command for this repository"
  value       = "aws ecr get-login-password --region ${data.aws_region.current.name} | docker login --username AWS --password-stdin ${aws_ecr_repository.main.repository_url}"
}

output "docker_build_command" {
  description = "Example Docker build command"
  value       = "docker build -t ${aws_ecr_repository.main.repository_url}:latest ."
}

output "docker_push_command" {
  description = "Example Docker push command"
  value       = "docker push ${aws_ecr_repository.main.repository_url}:latest"
}