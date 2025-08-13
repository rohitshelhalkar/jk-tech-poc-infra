# Outputs for Monitoring Module

output "cloudwatch_dashboard_name" {
  description = "Name of the CloudWatch dashboard"
  value       = aws_cloudwatch_dashboard.main.dashboard_name
}

output "cloudwatch_dashboard_url" {
  description = "URL of the CloudWatch dashboard"
  value       = "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
}

output "log_group_name" {
  description = "CloudWatch log group name"
  value       = aws_cloudwatch_log_group.app.name
}

output "log_group_arn" {
  description = "CloudWatch log group ARN"
  value       = aws_cloudwatch_log_group.app.arn
}

output "sns_topic_arn" {
  description = "SNS topic ARN for alerts"
  value       = local.sns_topic_arn
}

output "sns_topic_name" {
  description = "SNS topic name for alerts"
  value       = var.sns_topic_arn != "" ? null : aws_sns_topic.alerts[0].name
}

# Alarm ARNs
output "ecs_cpu_alarm_arn" {
  description = "ECS CPU utilization alarm ARN"
  value       = aws_cloudwatch_metric_alarm.ecs_cpu_high.arn
}

output "ecs_memory_alarm_arn" {
  description = "ECS memory utilization alarm ARN"
  value       = aws_cloudwatch_metric_alarm.ecs_memory_high.arn
}

output "ecs_task_count_alarm_arn" {
  description = "ECS task count alarm ARN"
  value       = aws_cloudwatch_metric_alarm.ecs_task_count_low.arn
}

output "alb_response_time_alarm_arn" {
  description = "ALB response time alarm ARN"
  value       = aws_cloudwatch_metric_alarm.alb_response_time_high.arn
}

output "alb_5xx_error_alarm_arn" {
  description = "ALB 5XX error alarm ARN"
  value       = aws_cloudwatch_metric_alarm.alb_5xx_errors.arn
}

output "alb_unhealthy_hosts_alarm_arn" {
  description = "ALB unhealthy hosts alarm ARN"
  value       = aws_cloudwatch_metric_alarm.alb_unhealthy_hosts.arn
}

output "rds_cpu_alarm_arn" {
  description = "RDS CPU utilization alarm ARN"
  value       = aws_cloudwatch_metric_alarm.rds_cpu_high.arn
}

output "rds_connections_alarm_arn" {
  description = "RDS connections alarm ARN"
  value       = aws_cloudwatch_metric_alarm.rds_connections_high.arn
}

output "rds_memory_alarm_arn" {
  description = "RDS memory alarm ARN"
  value       = aws_cloudwatch_metric_alarm.rds_memory_low.arn
}

output "app_error_rate_alarm_arn" {
  description = "Application error rate alarm ARN"
  value       = aws_cloudwatch_metric_alarm.app_error_rate.arn
}

output "app_response_time_alarm_arn" {
  description = "Application response time alarm ARN"
  value       = aws_cloudwatch_metric_alarm.app_response_time.arn
}

output "overall_health_alarm_arn" {
  description = "Overall health composite alarm ARN"
  value       = aws_cloudwatch_composite_alarm.overall_health.arn
}

# CloudWatch Insights Query Names
output "cloudwatch_insights_queries" {
  description = "CloudWatch Insights query definitions"
  value = {
    error_analysis       = aws_cloudwatch_query_definition.error_analysis.name
    performance_analysis = aws_cloudwatch_query_definition.performance_analysis.name
    request_analysis     = aws_cloudwatch_query_definition.request_analysis.name
  }
}

# Log Metric Filter Names
output "log_metric_filters" {
  description = "CloudWatch log metric filter names"
  value = {
    error_count     = aws_cloudwatch_log_metric_filter.error_count.name
    response_time   = aws_cloudwatch_log_metric_filter.response_time.name
  }
}

# Useful URLs for monitoring
output "monitoring_urls" {
  description = "Useful URLs for monitoring and troubleshooting"
  value = {
    dashboard     = "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
    logs          = "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#logsV2:log-groups/log-group/${replace(aws_cloudwatch_log_group.app.name, "/", "$252F")}"
    alarms        = "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#alarmsV2:?~(search~'${var.name_prefix})"
    insights      = "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#logsV2:logs-insights"
    metrics       = "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#metricsV2:graph=~();query=~'*7bAWS*2fECS*2cServiceName*2cClusterName*7d~'${var.service_name}~'${var.cluster_name}"
  }
}

# Configuration summary
output "monitoring_configuration" {
  description = "Summary of monitoring configuration"
  value = {
    log_retention_days              = var.log_retention_days
    cpu_threshold_high             = var.cpu_threshold_high
    memory_threshold_high          = var.memory_threshold_high
    response_time_threshold        = var.response_time_threshold
    error_5xx_threshold           = var.error_5xx_threshold
    db_cpu_threshold_high         = var.db_cpu_threshold_high
    db_connections_threshold      = var.db_connections_threshold
    app_error_threshold           = var.app_error_threshold
    app_response_time_threshold   = var.app_response_time_threshold
    alert_evaluation_periods     = var.alert_evaluation_periods
    alert_period_seconds         = var.alert_period_seconds
  }
}