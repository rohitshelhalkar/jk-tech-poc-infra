# Database Module for User Document Management API
# This module creates an RDS PostgreSQL database with proper configuration

# Data sources
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

# Random password for database (if not provided)
resource "random_password" "master_password" {
  count   = var.master_password == "" ? 1 : 0
  length  = 16
  special = true
}

# DB Parameter Group for PostgreSQL optimization
resource "aws_db_parameter_group" "main" {
  family = "postgres${split(".", var.engine_version)[0]}"
  name   = "${var.name_prefix}-postgres-params"
  
  # Optimized parameters for the application
  parameter {
    name  = "shared_preload_libraries"
    value = "pg_stat_statements"
  }
  
  parameter {
    name  = "log_statement"
    value = "all"
  }
  
  parameter {
    name  = "log_min_duration_statement"
    value = "1000"  # Log queries taking more than 1 second
  }
  
  parameter {
    name  = "log_checkpoints"
    value = "1"
  }
  
  parameter {
    name  = "log_connections"
    value = "1"
  }
  
  parameter {
    name  = "log_disconnections"
    value = "1"
  }
  
  parameter {
    name  = "log_lock_waits"
    value = "1"
  }
  
  # Connection and memory settings
  parameter {
    name  = "max_connections"
    value = "100"
  }
  
  parameter {
    name  = "shared_buffers"
    value = "{DBInstanceClassMemory/4}"
  }
  
  parameter {
    name  = "effective_cache_size"
    value = "{DBInstanceClassMemory*3/4}"
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-postgres-params"
    Type = "DB Parameter Group"
  })
}

# DB Subnet Group (passed from VPC module)
resource "aws_db_subnet_group" "main" {
  count = var.db_subnet_group_name == "" ? 1 : 0
  
  name       = "${var.name_prefix}-db-subnet-group"
  subnet_ids = var.subnet_ids
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-db-subnet-group"
    Type = "DB Subnet Group"
  })
}

# KMS Key for database encryption
resource "aws_kms_key" "database" {
  count = var.storage_encrypted ? 1 : 0
  
  description             = "KMS key for ${var.name_prefix} database encryption"
  deletion_window_in_days = 7
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-database-kms-key"
    Type = "KMS Key"
  })
}

# KMS Key Alias
resource "aws_kms_alias" "database" {
  count = var.storage_encrypted ? 1 : 0
  
  name          = "alias/${var.name_prefix}-database"
  target_key_id = aws_kms_key.database[0].key_id
}

# RDS Instance
resource "aws_db_instance" "main" {
  # Basic configuration
  identifier = "${var.name_prefix}-database"
  
  # Engine configuration
  engine                = "postgres"
  engine_version        = var.engine_version
  instance_class        = var.instance_class
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = var.storage_type
  storage_encrypted     = var.storage_encrypted
  kms_key_id           = var.storage_encrypted ? aws_kms_key.database[0].arn : null
  
  # Database configuration
  db_name  = var.db_name
  username = var.master_username
  password = var.master_password != "" ? var.master_password : random_password.master_password[0].result
  port     = 5432
  
  # Network configuration
  db_subnet_group_name   = var.db_subnet_group_name != "" ? var.db_subnet_group_name : aws_db_subnet_group.main[0].name
  vpc_security_group_ids = var.vpc_security_group_ids
  publicly_accessible    = var.publicly_accessible
  
  # High availability and backup
  multi_az               = var.multi_az
  backup_retention_period = var.backup_retention_period
  backup_window          = var.backup_window
  maintenance_window     = var.maintenance_window
  copy_tags_to_snapshot  = true
  delete_automated_backups = var.delete_automated_backups
  
  # Parameter and option groups
  parameter_group_name = aws_db_parameter_group.main.name
  
  # Monitoring and logging
  monitoring_interval                   = var.monitoring_interval
  monitoring_role_arn                  = var.monitoring_interval > 0 ? aws_iam_role.enhanced_monitoring[0].arn : null
  performance_insights_enabled         = var.performance_insights_enabled
  performance_insights_retention_period = var.performance_insights_enabled ? var.performance_insights_retention_period : null
  enabled_cloudwatch_logs_exports      = var.enabled_cloudwatch_logs_exports
  
  # Deletion protection and final snapshot
  deletion_protection       = var.deletion_protection
  skip_final_snapshot      = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name_prefix}-final-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"
  
  # Auto minor version upgrade
  auto_minor_version_upgrade = var.auto_minor_version_upgrade
  
  # Apply changes immediately (use with caution in production)
  apply_immediately = var.apply_immediately
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-database"
    Type = "RDS Instance"
  })
  
  depends_on = [
    aws_db_parameter_group.main
  ]
  
  lifecycle {
    ignore_changes = [
      password,  # Ignore password changes to prevent drift
      final_snapshot_identifier
    ]
  }
}

# Enhanced Monitoring IAM Role
resource "aws_iam_role" "enhanced_monitoring" {
  count = var.monitoring_interval > 0 ? 1 : 0
  
  name = "${var.name_prefix}-rds-enhanced-monitoring"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
      }
    ]
  })
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-rds-enhanced-monitoring"
    Type = "IAM Role"
  })
}

# Enhanced Monitoring IAM Role Policy Attachment
resource "aws_iam_role_policy_attachment" "enhanced_monitoring" {
  count = var.monitoring_interval > 0 ? 1 : 0
  
  role       = aws_iam_role.enhanced_monitoring[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# Read Replica (optional, for high-traffic production workloads)
resource "aws_db_instance" "read_replica" {
  count = var.create_read_replica ? 1 : 0
  
  identifier = "${var.name_prefix}-database-read-replica"
  
  # Read replica configuration
  replicate_source_db = aws_db_instance.main.identifier
  instance_class      = var.read_replica_instance_class != "" ? var.read_replica_instance_class : var.instance_class
  
  # Monitoring
  monitoring_interval = var.monitoring_interval
  monitoring_role_arn = var.monitoring_interval > 0 ? aws_iam_role.enhanced_monitoring[0].arn : null
  
  # Performance Insights
  performance_insights_enabled = var.performance_insights_enabled
  
  # Auto minor version upgrade
  auto_minor_version_upgrade = var.auto_minor_version_upgrade
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-database-read-replica"
    Type = "RDS Read Replica"
  })
}

# CloudWatch Alarms for database monitoring
resource "aws_cloudwatch_metric_alarm" "database_cpu" {
  alarm_name          = "${var.name_prefix}-database-cpu-utilization"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors database CPU utilization"
  alarm_actions       = var.alarm_actions
  
  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-database-cpu-alarm"
    Type = "CloudWatch Alarm"
  })
}

resource "aws_cloudwatch_metric_alarm" "database_connections" {
  alarm_name          = "${var.name_prefix}-database-connections"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "This metric monitors database connections"
  alarm_actions       = var.alarm_actions
  
  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-database-connections-alarm"
    Type = "CloudWatch Alarm"
  })
}

resource "aws_cloudwatch_metric_alarm" "database_freeable_memory" {
  alarm_name          = "${var.name_prefix}-database-freeable-memory"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "FreeableMemory"
  namespace           = "AWS/RDS"
  period              = "300"
  statistic           = "Average"
  threshold           = "134217728"  # 128 MB in bytes
  alarm_description   = "This metric monitors database freeable memory"
  alarm_actions       = var.alarm_actions
  
  dimensions = {
    DBInstanceIdentifier = aws_db_instance.main.id
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-database-memory-alarm"
    Type = "CloudWatch Alarm"
  })
}

# Store database password in Systems Manager Parameter Store
resource "aws_ssm_parameter" "database_password" {
  name  = "/${var.name_prefix}/database/password"
  type  = "SecureString"
  value = var.master_password != "" ? var.master_password : random_password.master_password[0].result
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-database-password"
    Type = "SSM Parameter"
  })
}