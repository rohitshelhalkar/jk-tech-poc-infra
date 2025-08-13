# Outputs for ECS Module

output "cluster_id" {
  description = "ECS cluster ID"
  value       = aws_ecs_cluster.main.id
}

output "cluster_arn" {
  description = "ECS cluster ARN"
  value       = aws_ecs_cluster.main.arn
}

output "cluster_name" {
  description = "ECS cluster name"
  value       = aws_ecs_cluster.main.name
}

output "service_id" {
  description = "ECS service ID"
  value       = aws_ecs_service.app.id
}

output "service_arn" {
  description = "ECS service ARN"
  value       = aws_ecs_service.app.arn
}

output "service_name" {
  description = "ECS service name"
  value       = aws_ecs_service.app.name
}

output "task_definition_arn" {
  description = "ECS task definition ARN"
  value       = aws_ecs_task_definition.app.arn
}

output "task_definition_family" {
  description = "ECS task definition family"
  value       = aws_ecs_task_definition.app.family
}

output "task_definition_revision" {
  description = "ECS task definition revision"
  value       = aws_ecs_task_definition.app.revision
}

output "log_group_name" {
  description = "CloudWatch log group name"
  value       = aws_cloudwatch_log_group.ecs.name
}

output "log_group_arn" {
  description = "CloudWatch log group ARN"
  value       = aws_cloudwatch_log_group.ecs.arn
}

output "autoscaling_target_resource_id" {
  description = "Auto Scaling target resource ID"
  value       = aws_appautoscaling_target.ecs_target.resource_id
}

output "cpu_scaling_policy_arn" {
  description = "CPU scaling policy ARN"
  value       = aws_appautoscaling_policy.ecs_policy_up.arn
}

output "memory_scaling_policy_arn" {
  description = "Memory scaling policy ARN"
  value       = aws_appautoscaling_policy.ecs_policy_memory.arn
}

output "cpu_alarm_arn" {
  description = "CPU utilization alarm ARN"
  value       = length(aws_cloudwatch_metric_alarm.service_cpu_high) > 0 ? aws_cloudwatch_metric_alarm.service_cpu_high[0].arn : null
}

output "memory_alarm_arn" {
  description = "Memory utilization alarm ARN"
  value       = length(aws_cloudwatch_metric_alarm.service_memory_high) > 0 ? aws_cloudwatch_metric_alarm.service_memory_high[0].arn : null
}

output "service_url" {
  description = "Service URL for health checks"
  value       = "http://localhost:${var.container_port}/api/health"
}