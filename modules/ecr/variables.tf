# Variables for ECR Module

variable "name_prefix" {
  description = "Name prefix for all resources"
  type        = string
}

variable "repository_name" {
  description = "Name of the ECR repository"
  type        = string
}

# Repository Configuration
variable "image_tag_mutability" {
  description = "Image tag mutability setting"
  type        = string
  default     = "MUTABLE"
  
  validation {
    condition     = contains(["MUTABLE", "IMMUTABLE"], var.image_tag_mutability)
    error_message = "Image tag mutability must be either 'MUTABLE' or 'IMMUTABLE'."
  }
}

variable "image_scanning_enabled" {
  description = "Enable image scanning on push"
  type        = bool
  default     = true
}

# Encryption
variable "encryption_type" {
  description = "Encryption type for the repository"
  type        = string
  default     = "AES256"
  
  validation {
    condition     = contains(["AES256", "KMS"], var.encryption_type)
    error_message = "Encryption type must be either 'AES256' or 'KMS'."
  }
}

# Lifecycle Policy
variable "lifecycle_policy_enabled" {
  description = "Enable lifecycle policy"
  type        = bool
  default     = true
}

variable "max_image_count" {
  description = "Maximum number of images to keep"
  type        = number
  default     = 10
}

variable "image_retention_days" {
  description = "Number of days to retain untagged images"
  type        = number
  default     = 7
}

# Cross-account Access
variable "enable_cross_account_access" {
  description = "Enable cross-account access"
  type        = bool
  default     = false
}

variable "allowed_read_principals" {
  description = "List of ARNs allowed to pull images"
  type        = list(string)
  default     = []
}

variable "allowed_write_principals" {
  description = "List of ARNs allowed to push images"
  type        = list(string)
  default     = []
}

# Monitoring and Notifications
variable "enable_cloudwatch_logging" {
  description = "Enable CloudWatch logging for ECR events"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 14
}

variable "enable_push_notifications" {
  description = "Enable push notifications via EventBridge"
  type        = bool
  default     = false
}

variable "sns_topic_arn" {
  description = "SNS topic ARN for notifications"
  type        = string
  default     = ""
}

# CodeBuild Integration
variable "create_codebuild_role" {
  description = "Create IAM role for CodeBuild ECR access"
  type        = bool
  default     = false
}

# Alarms
variable "alarm_actions" {
  description = "List of ARNs to notify when alarm triggers"
  type        = list(string)
  default     = []
}

variable "repository_size_threshold" {
  description = "Repository size threshold in bytes for alarm"
  type        = number
  default     = 5000000000  # 5 GB
}

variable "scan_findings_threshold" {
  description = "Number of scan findings to trigger alarm"
  type        = number
  default     = 5
}

variable "tags" {
  description = "A map of tags to assign to the resources"
  type        = map(string)
  default     = {}
}