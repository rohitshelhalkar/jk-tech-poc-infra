# EFS Module for User Document Management API
# This module creates an EFS file system for shared document storage

# Data sources
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

# KMS Key for EFS encryption
resource "aws_kms_key" "efs" {
  count = var.encrypted ? 1 : 0
  
  description             = "KMS key for ${var.name_prefix} EFS encryption"
  deletion_window_in_days = 7
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow EFS Service"
        Effect = "Allow"
        Principal = {
          Service = "elasticfilesystem.amazonaws.com"
        }
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-efs-kms-key"
    Type = "KMS Key"
  })
}

# KMS Key Alias
resource "aws_kms_alias" "efs" {
  count = var.encrypted ? 1 : 0
  
  name          = "alias/${var.name_prefix}-efs"
  target_key_id = aws_kms_key.efs[0].key_id
}

# EFS File System
resource "aws_efs_file_system" "main" {
  creation_token = "${var.name_prefix}-efs"
  
  # Performance configuration
  performance_mode = var.performance_mode
  throughput_mode  = var.throughput_mode
  
  # Provisioned throughput (only if throughput_mode is "provisioned")
  provisioned_throughput_in_mibps = var.throughput_mode == "provisioned" ? var.provisioned_throughput_in_mibps : null
  
  # Encryption
  encrypted  = var.encrypted
  kms_key_id = var.encrypted ? aws_kms_key.efs[0].arn : null
  
  # Lifecycle policy
  dynamic "lifecycle_policy" {
    for_each = var.transition_to_ia != "" ? [1] : []
    content {
      transition_to_ia = var.transition_to_ia
    }
  }
  
  dynamic "lifecycle_policy" {
    for_each = var.transition_to_primary_storage_class != "" ? [1] : []
    content {
      transition_to_primary_storage_class = var.transition_to_primary_storage_class
    }
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-efs"
    Type = "EFS File System"
  })
}

# EFS Mount Targets (one per subnet/AZ)
resource "aws_efs_mount_target" "main" {
  count = length(var.subnet_ids)
  
  file_system_id  = aws_efs_file_system.main.id
  subnet_id       = var.subnet_ids[count.index]
  security_groups = var.security_group_ids
  
  depends_on = [aws_efs_file_system.main]
}

# EFS Access Point for application
resource "aws_efs_access_point" "app" {
  file_system_id = aws_efs_file_system.main.id
  
  # Root directory configuration
  root_directory {
    path = "/uploads"
    
    creation_info {
      owner_gid   = 1000
      owner_uid   = 1000
      permissions = "0755"
    }
  }
  
  # POSIX user configuration
  posix_user {
    gid = 1000
    uid = 1000
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-efs-access-point"
    Type = "EFS Access Point"
  })
}

# EFS Backup Policy
resource "aws_efs_backup_policy" "main" {
  file_system_id = aws_efs_file_system.main.id
  
  backup_policy {
    status = var.enable_backup_policy ? "ENABLED" : "DISABLED"
  }
}

# EFS File System Policy for additional security
resource "aws_efs_file_system_policy" "main" {
  file_system_id = aws_efs_file_system.main.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowRootAccess"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = [
          "elasticfilesystem:*"
        ]
        Resource = aws_efs_file_system.main.arn
      },
      {
        Sid    = "RequireSSL"
        Effect = "Deny"
        Principal = "*"
        Action = "*"
        Resource = aws_efs_file_system.main.arn
        Condition = {
          Bool = {
            "aws:SecureTransport" = "false"
          }
        }
      }
    ]
  })
}

# CloudWatch Log Group for EFS performance monitoring
resource "aws_cloudwatch_log_group" "efs_performance" {
  count = var.enable_cloudwatch_logging ? 1 : 0
  
  name              = "/aws/efs/performance/${var.name_prefix}"
  retention_in_days = var.log_retention_days
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-efs-performance-logs"
    Type = "CloudWatch Log Group"
  })
}

# CloudWatch Alarms for EFS monitoring
resource "aws_cloudwatch_metric_alarm" "efs_connections" {
  count = length(var.alarm_actions) > 0 ? 1 : 0
  
  alarm_name          = "${var.name_prefix}-efs-client-connections"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "ClientConnections"
  namespace           = "AWS/EFS"
  period              = "300"
  statistic           = "Sum"
  threshold           = "100"
  alarm_description   = "This metric monitors EFS client connections"
  alarm_actions       = var.alarm_actions
  
  dimensions = {
    FileSystemId = aws_efs_file_system.main.id
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-efs-connections-alarm"
    Type = "CloudWatch Alarm"
  })
}

resource "aws_cloudwatch_metric_alarm" "efs_burst_credit_balance" {
  count = length(var.alarm_actions) > 0 && var.throughput_mode == "bursting" ? 1 : 0
  
  alarm_name          = "${var.name_prefix}-efs-burst-credit-balance"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "BurstCreditBalance"
  namespace           = "AWS/EFS"
  period              = "300"
  statistic           = "Average"
  threshold           = "1000000000"  # 1 GB in bytes
  alarm_description   = "This metric monitors EFS burst credit balance"
  alarm_actions       = var.alarm_actions
  
  dimensions = {
    FileSystemId = aws_efs_file_system.main.id
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-efs-burst-credits-alarm"
    Type = "CloudWatch Alarm"
  })
}

# EFS Replication (for disaster recovery in production)
resource "aws_efs_replication_configuration" "main" {
  count = var.enable_replication ? 1 : 0
  
  source_file_system_id = aws_efs_file_system.main.id
  
  destination {
    region = var.replication_destination_region
    
    # Optional: specify different KMS key for destination
    # kms_key_id = var.replication_kms_key_id
  }
}

# EFS File System Tags
resource "aws_efs_file_system_policy" "tag_based_access" {
  count = var.enable_tag_based_access ? 1 : 0
  
  file_system_id = aws_efs_file_system.main.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "RequireTaggedResources"
        Effect = "Allow"
        Principal = "*"
        Action = [
          "elasticfilesystem:CreateAccessPoint",
          "elasticfilesystem:DeleteAccessPoint"
        ]
        Resource = aws_efs_file_system.main.arn
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = data.aws_region.current.name
          }
        }
      }
    ]
  })
}