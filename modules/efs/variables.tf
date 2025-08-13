# Variables for EFS Module

variable "name_prefix" {
  description = "Name prefix for all resources"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for EFS mount targets"
  type        = list(string)
}

variable "security_group_ids" {
  description = "List of security group IDs for EFS mount targets"
  type        = list(string)
}

# EFS Configuration
variable "performance_mode" {
  description = "EFS performance mode"
  type        = string
  default     = "generalPurpose"
  
  validation {
    condition     = contains(["generalPurpose", "maxIO"], var.performance_mode)
    error_message = "Performance mode must be either 'generalPurpose' or 'maxIO'."
  }
}

variable "throughput_mode" {
  description = "EFS throughput mode"
  type        = string
  default     = "bursting"
  
  validation {
    condition     = contains(["bursting", "provisioned"], var.throughput_mode)
    error_message = "Throughput mode must be either 'bursting' or 'provisioned'."
  }
}

variable "provisioned_throughput_in_mibps" {
  description = "Provisioned throughput in MiB/s (required if throughput_mode is provisioned)"
  type        = number
  default     = null
}

# Encryption
variable "encrypted" {
  description = "Enable encryption at rest"
  type        = bool
  default     = true
}

# Lifecycle Management
variable "transition_to_ia" {
  description = "Transition files to Infrequent Access storage class"
  type        = string
  default     = "AFTER_30_DAYS"
  
  validation {
    condition = contains([
      "", "AFTER_7_DAYS", "AFTER_14_DAYS", "AFTER_30_DAYS", 
      "AFTER_60_DAYS", "AFTER_90_DAYS"
    ], var.transition_to_ia)
    error_message = "Invalid transition_to_ia value."
  }
}

variable "transition_to_primary_storage_class" {
  description = "Transition files back to primary storage class"
  type        = string
  default     = "AFTER_1_ACCESS"
  
  validation {
    condition = contains([
      "", "AFTER_1_ACCESS"
    ], var.transition_to_primary_storage_class)
    error_message = "Invalid transition_to_primary_storage_class value."
  }
}

# Backup
variable "enable_backup_policy" {
  description = "Enable automatic backups"
  type        = bool
  default     = true
}

# Monitoring and Logging
variable "enable_cloudwatch_logging" {
  description = "Enable CloudWatch logging for EFS"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 14
}

variable "alarm_actions" {
  description = "List of ARNs to notify when alarm triggers"
  type        = list(string)
  default     = []
}

# Replication
variable "enable_replication" {
  description = "Enable EFS replication for disaster recovery"
  type        = bool
  default     = false
}

variable "replication_destination_region" {
  description = "Destination region for EFS replication"
  type        = string
  default     = "us-east-1"
}

variable "replication_kms_key_id" {
  description = "KMS key ID for replication destination"
  type        = string
  default     = ""
}

# Security
variable "enable_tag_based_access" {
  description = "Enable tag-based access control"
  type        = bool
  default     = false
}

variable "tags" {
  description = "A map of tags to assign to the resources"
  type        = map(string)
  default     = {}
}