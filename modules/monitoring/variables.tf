# Variables for Monitoring Module

variable "name_prefix" {
  description = "Name prefix for all resources"
  type        = string
}

# ECS Configuration
variable "cluster_name" {
  description = "ECS cluster name"
  type        = string
}

variable "service_name" {
  description = "ECS service name"
  type        = string
}

# Database Configuration
variable "db_instance_id" {
  description = "RDS instance identifier"
  type        = string
}

# Load Balancer Configuration
variable "load_balancer_arn_suffix" {
  description = "Application Load Balancer ARN suffix"
  type        = string
}

variable "target_group_arn_suffix" {
  description = "Target Group ARN suffix"
  type        = string
}

# SNS Configuration
variable "sns_topic_arn" {
  description = "SNS topic ARN for alerts (will create one if not provided)"
  type        = string
  default     = ""
}

# Log Configuration
variable "log_retention_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 14
  
  validation {
    condition = contains([
      1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653
    ], var.log_retention_days)
    error_message = "Log retention days must be a valid CloudWatch retention period."
  }
}

# Alarm Thresholds

# ECS Thresholds
variable "cpu_threshold_high" {
  description = "High CPU utilization threshold for ECS (percentage)"
  type        = number
  default     = 80
  
  validation {
    condition     = var.cpu_threshold_high > 0 && var.cpu_threshold_high <= 100
    error_message = "CPU threshold must be between 1 and 100."
  }
}

variable "memory_threshold_high" {
  description = "High memory utilization threshold for ECS (percentage)"
  type        = number
  default     = 80
  
  validation {
    condition     = var.memory_threshold_high > 0 && var.memory_threshold_high <= 100
    error_message = "Memory threshold must be between 1 and 100."
  }
}

# ALB Thresholds
variable "response_time_threshold" {
  description = "Response time threshold for ALB (seconds)"
  type        = number
  default     = 2.0
  
  validation {
    condition     = var.response_time_threshold > 0
    error_message = "Response time threshold must be greater than 0."
  }
}

variable "error_5xx_threshold" {
  description = "5XX error count threshold for ALB"
  type        = number
  default     = 10
  
  validation {
    condition     = var.error_5xx_threshold >= 0
    error_message = "Error threshold must be 0 or greater."
  }
}

# RDS Thresholds
variable "db_cpu_threshold_high" {
  description = "High CPU utilization threshold for RDS (percentage)"
  type        = number
  default     = 80
  
  validation {
    condition     = var.db_cpu_threshold_high > 0 && var.db_cpu_threshold_high <= 100
    error_message = "Database CPU threshold must be between 1 and 100."
  }
}

variable "db_connections_threshold" {
  description = "High connection count threshold for RDS"
  type        = number
  default     = 80
  
  validation {
    condition     = var.db_connections_threshold > 0
    error_message = "Database connections threshold must be greater than 0."
  }
}

variable "db_memory_threshold_low" {
  description = "Low freeable memory threshold for RDS (bytes)"
  type        = number
  default     = 134217728  # 128 MB
  
  validation {
    condition     = var.db_memory_threshold_low > 0
    error_message = "Database memory threshold must be greater than 0."
  }
}

# Application Thresholds
variable "app_error_threshold" {
  description = "Application error count threshold"
  type        = number
  default     = 5
  
  validation {
    condition     = var.app_error_threshold >= 0
    error_message = "Application error threshold must be 0 or greater."
  }
}

variable "app_response_time_threshold" {
  description = "Application response time threshold (milliseconds)"
  type        = number
  default     = 1000
  
  validation {
    condition     = var.app_response_time_threshold > 0
    error_message = "Application response time threshold must be greater than 0."
  }
}

# Monitoring Configuration
variable "enable_detailed_monitoring" {
  description = "Enable detailed monitoring with additional metrics"
  type        = bool
  default     = false
}

variable "enable_custom_metrics" {
  description = "Enable custom application metrics"
  type        = bool
  default     = true
}

variable "enable_log_insights" {
  description = "Enable CloudWatch Logs Insights queries"
  type        = bool
  default     = true
}

variable "dashboard_time_range" {
  description = "Default time range for dashboard widgets"
  type        = string
  default     = "PT3H"  # 3 hours
  
  validation {
    condition = contains([
      "PT1H", "PT3H", "PT6H", "PT12H", "P1D", "P3D", "P1W", "P1M"
    ], var.dashboard_time_range)
    error_message = "Invalid time range. Must be a valid ISO 8601 duration."
  }
}

# Alert Configuration
variable "alert_evaluation_periods" {
  description = "Number of evaluation periods for alarms"
  type        = number
  default     = 2
  
  validation {
    condition     = var.alert_evaluation_periods >= 1 && var.alert_evaluation_periods <= 5
    error_message = "Evaluation periods must be between 1 and 5."
  }
}

variable "alert_period_seconds" {
  description = "Period for alarm evaluation in seconds"
  type        = number
  default     = 300
  
  validation {
    condition = contains([
      60, 300, 900, 3600, 21600, 86400
    ], var.alert_period_seconds)
    error_message = "Alert period must be a valid CloudWatch period."
  }
}

variable "tags" {
  description = "A map of tags to assign to the resources"
  type        = map(string)
  default     = {}
}