# Outputs for EFS Module

output "file_system_id" {
  description = "EFS file system ID"
  value       = aws_efs_file_system.main.id
}

output "file_system_arn" {
  description = "EFS file system ARN"
  value       = aws_efs_file_system.main.arn
}

output "file_system_dns_name" {
  description = "EFS file system DNS name"
  value       = aws_efs_file_system.main.dns_name
}

output "access_point_id" {
  description = "EFS access point ID"
  value       = aws_efs_access_point.app.id
}

output "access_point_arn" {
  description = "EFS access point ARN"
  value       = aws_efs_access_point.app.arn
}

output "mount_target_ids" {
  description = "List of EFS mount target IDs"
  value       = aws_efs_mount_target.main[*].id
}

output "mount_target_dns_names" {
  description = "List of EFS mount target DNS names"
  value       = aws_efs_mount_target.main[*].dns_name
}

output "mount_target_network_interface_ids" {
  description = "List of EFS mount target network interface IDs"
  value       = aws_efs_mount_target.main[*].network_interface_id
}

output "kms_key_id" {
  description = "KMS key ID for EFS encryption"
  value       = var.encrypted ? aws_kms_key.efs[0].key_id : null
}

output "kms_key_arn" {
  description = "KMS key ARN for EFS encryption"
  value       = var.encrypted ? aws_kms_key.efs[0].arn : null
}

output "backup_policy_status" {
  description = "EFS backup policy status"
  value       = aws_efs_backup_policy.main.backup_policy[0].status
}

output "replication_configuration_id" {
  description = "EFS replication configuration ID"
  value       = var.enable_replication ? aws_efs_replication_configuration.main[0].id : null
}