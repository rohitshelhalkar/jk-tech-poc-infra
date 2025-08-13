# Monitoring Module for User Document Management API
# This module creates CloudWatch dashboards, alarms, and log aggregation

# Data sources
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

# CloudWatch Log Group for application logs
resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${var.name_prefix}"
  retention_in_days = var.log_retention_days
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-app-logs"
    Type = "CloudWatch Log Group"
  })
}

# CloudWatch Dashboard
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.name_prefix}-dashboard"
  
  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        
        properties = {
          metrics = [
            ["AWS/ECS", "CPUUtilization", "ServiceName", var.service_name, "ClusterName", var.cluster_name],
            [".", "MemoryUtilization", ".", ".", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "ECS Service - CPU and Memory Utilization"
          period  = 300
          stat    = "Average"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        
        properties = {
          metrics = [
            ["AWS/ECS", "RunningTaskCount", "ServiceName", var.service_name, "ClusterName", var.cluster_name],
            [".", "PendingTaskCount", ".", ".", ".", "."],
            [".", "DesiredCount", ".", ".", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "ECS Service - Task Counts"
          period  = 300
          stat    = "Average"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        
        properties = {
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.load_balancer_arn_suffix],
            [".", "TargetResponseTime", ".", "."],
            [".", "HTTPCode_Target_2XX_Count", ".", "."],
            [".", "HTTPCode_Target_4XX_Count", ".", "."],
            [".", "HTTPCode_Target_5XX_Count", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "Application Load Balancer - Requests and Response Times"
          period  = 300
          stat    = "Sum"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        
        properties = {
          metrics = [
            ["AWS/RDS", "CPUUtilization", "DBInstanceIdentifier", var.db_instance_id],
            [".", "DatabaseConnections", ".", "."],
            [".", "FreeableMemory", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "RDS Database - Performance Metrics"
          period  = 300
          stat    = "Average"
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 12
        width  = 24
        height = 6
        
        properties = {
          query   = "SOURCE '${aws_cloudwatch_log_group.app.name}'\n| fields @timestamp, @message\n| filter @message like /ERROR/\n| sort @timestamp desc\n| limit 100"
          region  = data.aws_region.current.name
          title   = "Recent Application Errors"
          view    = "table"
        }
      }
    ]
  })
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-dashboard"
    Type = "CloudWatch Dashboard"
  })
}

# SNS Topic for alerts (if not provided)
resource "aws_sns_topic" "alerts" {
  count = var.sns_topic_arn == "" ? 1 : 0
  
  name = "${var.name_prefix}-alerts"
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alerts"
    Type = "SNS Topic"
  })
}

# SNS Topic Policy
resource "aws_sns_topic_policy" "alerts" {
  count = var.sns_topic_arn == "" ? 1 : 0
  
  arn = aws_sns_topic.alerts[0].arn
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "cloudwatch.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.alerts[0].arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# Local variable for SNS topic ARN
locals {
  sns_topic_arn = var.sns_topic_arn != "" ? var.sns_topic_arn : aws_sns_topic.alerts[0].arn
}

# CloudWatch Alarms

# ECS Service CPU Utilization Alarm
resource "aws_cloudwatch_metric_alarm" "ecs_cpu_high" {
  alarm_name          = "${var.name_prefix}-ecs-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.cpu_threshold_high
  alarm_description   = "This metric monitors ECS service CPU utilization"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  
  dimensions = {
    ServiceName = var.service_name
    ClusterName = var.cluster_name
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecs-cpu-high"
    Type = "CloudWatch Alarm"
  })
}

# ECS Service Memory Utilization Alarm
resource "aws_cloudwatch_metric_alarm" "ecs_memory_high" {
  alarm_name          = "${var.name_prefix}-ecs-memory-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "MemoryUtilization"
  namespace           = "AWS/ECS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.memory_threshold_high
  alarm_description   = "This metric monitors ECS service memory utilization"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  
  dimensions = {
    ServiceName = var.service_name
    ClusterName = var.cluster_name
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecs-memory-high"
    Type = "CloudWatch Alarm"
  })
}

# ECS Service Running Task Count Alarm
resource "aws_cloudwatch_metric_alarm" "ecs_task_count_low" {
  alarm_name          = "${var.name_prefix}-ecs-task-count-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "RunningTaskCount"
  namespace           = "AWS/ECS"
  period              = "300"
  statistic           = "Average"
  threshold           = "1"
  alarm_description   = "This metric monitors ECS service running task count"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  
  dimensions = {
    ServiceName = var.service_name
    ClusterName = var.cluster_name
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecs-task-count-low"
    Type = "CloudWatch Alarm"
  })
}

# ALB Response Time Alarm
resource "aws_cloudwatch_metric_alarm" "alb_response_time_high" {
  alarm_name          = "${var.name_prefix}-alb-response-time-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Average"
  threshold           = var.response_time_threshold
  alarm_description   = "This metric monitors ALB response time"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  
  dimensions = {
    LoadBalancer = var.load_balancer_arn_suffix
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alb-response-time-high"
    Type = "CloudWatch Alarm"
  })
}

# ALB 5XX Error Alarm
resource "aws_cloudwatch_metric_alarm" "alb_5xx_errors" {
  alarm_name          = "${var.name_prefix}-alb-5xx-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Sum"
  threshold           = var.error_5xx_threshold
  alarm_description   = "This metric monitors ALB 5XX errors"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  treat_missing_data  = "notBreaching"
  
  dimensions = {
    LoadBalancer = var.load_balancer_arn_suffix
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alb-5xx-errors"
    Type = "CloudWatch Alarm"
  })
}

# ALB Unhealthy Host Count Alarm
resource "aws_cloudwatch_metric_alarm" "alb_unhealthy_hosts" {
  alarm_name          = "${var.name_prefix}-alb-unhealthy-hosts"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Average"
  threshold           = "0"
  alarm_description   = "This metric monitors unhealthy ALB targets"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  
  dimensions = {
    LoadBalancer  = var.load_balancer_arn_suffix
    TargetGroup   = var.target_group_arn_suffix
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alb-unhealthy-hosts"
    Type = "CloudWatch Alarm"
  })
}

# RDS CPU Utilization Alarm
resource "aws_cloudwatch_metric_alarm" "rds_cpu_high" {
  alarm_name          = "${var.name_prefix}-rds-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.db_cpu_threshold_high
  alarm_description   = "This metric monitors RDS CPU utilization"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  
  dimensions = {
    DBInstanceIdentifier = var.db_instance_id
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-rds-cpu-high"
    Type = "CloudWatch Alarm"
  })
}

# RDS Connection Count Alarm
resource "aws_cloudwatch_metric_alarm" "rds_connections_high" {
  alarm_name          = "${var.name_prefix}-rds-connections-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.db_connections_threshold
  alarm_description   = "This metric monitors RDS connection count"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  
  dimensions = {
    DBInstanceIdentifier = var.db_instance_id
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-rds-connections-high"
    Type = "CloudWatch Alarm"
  })
}

# RDS Free Memory Alarm
resource "aws_cloudwatch_metric_alarm" "rds_memory_low" {
  alarm_name          = "${var.name_prefix}-rds-memory-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "FreeableMemory"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.db_memory_threshold_low
  alarm_description   = "This metric monitors RDS freeable memory"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  
  dimensions = {
    DBInstanceIdentifier = var.db_instance_id
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-rds-memory-low"
    Type = "CloudWatch Alarm"
  })
}

# Application Error Rate Alarm (based on logs)
resource "aws_cloudwatch_log_metric_filter" "error_count" {
  name           = "${var.name_prefix}-error-count"
  log_group_name = aws_cloudwatch_log_group.app.name
  pattern        = "[timestamp, request_id, level=\"ERROR\", ...]"
  
  metric_transformation {
    name      = "ErrorCount"
    namespace = "Application/${var.name_prefix}"
    value     = "1"
  }
}

resource "aws_cloudwatch_metric_alarm" "app_error_rate" {
  alarm_name          = "${var.name_prefix}-app-error-rate"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "ErrorCount"
  namespace           = "Application/${var.name_prefix}"
  period              = "300"
  statistic           = "Sum"
  threshold           = var.app_error_threshold
  alarm_description   = "This metric monitors application error rate"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  treat_missing_data  = "notBreaching"
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-app-error-rate"
    Type = "CloudWatch Alarm"
  })
}

# Application Response Time Alarm (custom metric)
resource "aws_cloudwatch_log_metric_filter" "response_time" {
  name           = "${var.name_prefix}-response-time"
  log_group_name = aws_cloudwatch_log_group.app.name
  pattern        = "[timestamp, request_id, level, duration, method, url, status_code]"
  
  metric_transformation {
    name      = "ResponseTime"
    namespace = "Application/${var.name_prefix}"
    value     = "$duration"
  }
}

resource "aws_cloudwatch_metric_alarm" "app_response_time" {
  alarm_name          = "${var.name_prefix}-app-response-time"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "ResponseTime"
  namespace           = "Application/${var.name_prefix}"
  period              = "300"
  statistic           = "Average"
  threshold           = var.app_response_time_threshold
  alarm_description   = "This metric monitors application response time"
  alarm_actions       = [local.sns_topic_arn]
  ok_actions          = [local.sns_topic_arn]
  treat_missing_data  = "notBreaching"
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-app-response-time"
    Type = "CloudWatch Alarm"
  })
}

# Composite Alarm for overall health
resource "aws_cloudwatch_composite_alarm" "overall_health" {
  alarm_name        = "${var.name_prefix}-overall-health"
  alarm_description = "Overall application health composite alarm"
  
  alarm_rule = join(" OR ", [
    "ALARM(${aws_cloudwatch_metric_alarm.ecs_cpu_high.alarm_name})",
    "ALARM(${aws_cloudwatch_metric_alarm.ecs_memory_high.alarm_name})",
    "ALARM(${aws_cloudwatch_metric_alarm.ecs_task_count_low.alarm_name})",
    "ALARM(${aws_cloudwatch_metric_alarm.alb_response_time_high.alarm_name})",
    "ALARM(${aws_cloudwatch_metric_alarm.alb_5xx_errors.alarm_name})",
    "ALARM(${aws_cloudwatch_metric_alarm.rds_cpu_high.alarm_name})"
  ])
  
  alarm_actions = [local.sns_topic_arn]
  ok_actions    = [local.sns_topic_arn]
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-overall-health"
    Type = "CloudWatch Composite Alarm"
  })
}

# CloudWatch Insights Queries
resource "aws_cloudwatch_query_definition" "error_analysis" {
  name = "${var.name_prefix}/error-analysis"
  
  log_group_names = [aws_cloudwatch_log_group.app.name]
  
  query_string = <<EOF
fields @timestamp, @message
| filter @message like /ERROR/
| stats count() by bin(5m)
| sort @timestamp desc
EOF
}

resource "aws_cloudwatch_query_definition" "performance_analysis" {
  name = "${var.name_prefix}/performance-analysis"
  
  log_group_names = [aws_cloudwatch_log_group.app.name]
  
  query_string = <<EOF
fields @timestamp, @message
| filter @message like /duration/
| parse @message /duration=(?<duration>\d+)/
| stats avg(duration), max(duration), min(duration) by bin(5m)
| sort @timestamp desc
EOF
}

resource "aws_cloudwatch_query_definition" "request_analysis" {
  name = "${var.name_prefix}/request-analysis"
  
  log_group_names = [aws_cloudwatch_log_group.app.name]
  
  query_string = <<EOF
fields @timestamp, @message
| filter @message like /HTTP/
| parse @message /(?<method>\w+) (?<path>\/\S*) (?<status>\d{3})/
| stats count() by method, status
| sort count desc
EOF
}