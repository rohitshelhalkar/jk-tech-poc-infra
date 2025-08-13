# ECR Module for User Document Management API
# This module creates an ECR repository for container images

# Data sources
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

# ECR Repository
resource "aws_ecr_repository" "main" {
  name                 = var.repository_name
  image_tag_mutability = var.image_tag_mutability
  
  # Image scanning configuration
  image_scanning_configuration {
    scan_on_push = var.image_scanning_enabled
  }
  
  # Encryption configuration
  encryption_configuration {
    encryption_type = var.encryption_type
    kms_key        = var.encryption_type == "KMS" ? aws_kms_key.ecr[0].arn : null
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecr-repository"
    Type = "ECR Repository"
  })
}

# KMS Key for ECR encryption (if KMS encryption is enabled)
resource "aws_kms_key" "ecr" {
  count = var.encryption_type == "KMS" ? 1 : 0
  
  description             = "KMS key for ${var.name_prefix} ECR encryption"
  deletion_window_in_days = 7
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecr-kms-key"
    Type = "KMS Key"
  })
}

# KMS Key Alias
resource "aws_kms_alias" "ecr" {
  count = var.encryption_type == "KMS" ? 1 : 0
  
  name          = "alias/${var.name_prefix}-ecr"
  target_key_id = aws_kms_key.ecr[0].key_id
}

# ECR Lifecycle Policy
resource "aws_ecr_lifecycle_policy" "main" {
  count = var.lifecycle_policy_enabled ? 1 : 0
  
  repository = aws_ecr_repository.main.name
  
  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last ${var.max_image_count} images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v", "release"]
          countType     = "imageCountMoreThan"
          countNumber   = var.max_image_count
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Keep images for ${var.image_retention_days} days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = var.image_retention_days
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 3
        description  = "Keep only one untagged image"
        selection = {
          tagStatus   = "untagged"
          countType   = "imageCountMoreThan"
          countNumber = 1
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

# ECR Repository Policy for cross-account access (if needed)
resource "aws_ecr_repository_policy" "main" {
  count = var.enable_cross_account_access ? 1 : 0
  
  repository = aws_ecr_repository.main.name
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowPull"
        Effect = "Allow"
        Principal = {
          AWS = var.allowed_read_principals
        }
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability"
        ]
      },
      {
        Sid    = "AllowPush"
        Effect = "Allow"
        Principal = {
          AWS = var.allowed_write_principals
        }
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability",
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload"
        ]
      }
    ]
  })
}

# CloudWatch Log Group for ECR events
resource "aws_cloudwatch_log_group" "ecr_events" {
  count = var.enable_cloudwatch_logging ? 1 : 0
  
  name              = "/aws/ecr/${var.repository_name}"
  retention_in_days = var.log_retention_days
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecr-events-logs"
    Type = "CloudWatch Log Group"
  })
}

# EventBridge Rule for ECR push events
resource "aws_cloudwatch_event_rule" "ecr_push" {
  count = var.enable_push_notifications ? 1 : 0
  
  name        = "${var.name_prefix}-ecr-push-events"
  description = "Capture ECR push events"
  
  event_pattern = jsonencode({
    source      = ["aws.ecr"]
    detail-type = ["ECR Image Action"]
    detail = {
      action-type      = ["PUSH"]
      repository-name  = [aws_ecr_repository.main.name]
      result          = ["SUCCESS"]
    }
  })
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecr-push-rule"
    Type = "EventBridge Rule"
  })
}

# EventBridge Target for ECR push events (SNS)
resource "aws_cloudwatch_event_target" "ecr_push_sns" {
  count = var.enable_push_notifications && var.sns_topic_arn != "" ? 1 : 0
  
  rule      = aws_cloudwatch_event_rule.ecr_push[0].name
  target_id = "ECRPushSNSTarget"
  arn       = var.sns_topic_arn
  
  input_transformer {
    input_paths = {
      repository = "$.detail.repository-name"
      tag        = "$.detail.image-tag"
      region     = "$.detail.region"
      account    = "$.account"
    }
    input_template = <<EOF
{
  "message": "New container image pushed to ECR",
  "repository": "<repository>",
  "tag": "<tag>",
  "region": "<region>",
  "account": "<account>",
  "repository_uri": "${aws_ecr_repository.main.repository_url}"
}
EOF
  }
}

# IAM Role for CodeBuild/CodePipeline ECR access
resource "aws_iam_role" "ecr_codebuild" {
  count = var.create_codebuild_role ? 1 : 0
  
  name = "${var.name_prefix}-ecr-codebuild-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = [
            "codebuild.amazonaws.com",
            "codepipeline.amazonaws.com"
          ]
        }
      }
    ]
  })
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecr-codebuild-role"
    Type = "IAM Role"
  })
}

# IAM Policy for CodeBuild ECR access
resource "aws_iam_role_policy" "ecr_codebuild" {
  count = var.create_codebuild_role ? 1 : 0
  
  name = "${var.name_prefix}-ecr-codebuild-policy"
  role = aws_iam_role.ecr_codebuild[0].id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ecr:GetAuthorizationToken"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability",
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload"
        ]
        Resource = aws_ecr_repository.main.arn
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/codebuild/${var.name_prefix}*"
      }
    ]
  })
}

# CloudWatch Alarms for ECR
resource "aws_cloudwatch_metric_alarm" "repository_size" {
  count = length(var.alarm_actions) > 0 ? 1 : 0
  
  alarm_name          = "${var.name_prefix}-ecr-repository-size"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "RepositorySizeInBytes"
  namespace           = "AWS/ECR"
  period              = "86400"  # 24 hours
  statistic           = "Maximum"
  threshold           = var.repository_size_threshold
  alarm_description   = "This metric monitors ECR repository size"
  alarm_actions       = var.alarm_actions
  treat_missing_data  = "notBreaching"
  
  dimensions = {
    RepositoryName = aws_ecr_repository.main.name
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecr-size-alarm"
    Type = "CloudWatch Alarm"
  })
}

# ECR Repository scan results alarm
resource "aws_cloudwatch_metric_alarm" "scan_findings" {
  count = var.image_scanning_enabled && length(var.alarm_actions) > 0 ? 1 : 0
  
  alarm_name          = "${var.name_prefix}-ecr-scan-findings"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "ScanFindingsCounts"
  namespace           = "AWS/ECR"
  period              = "300"
  statistic           = "Maximum"
  threshold           = var.scan_findings_threshold
  alarm_description   = "This metric monitors ECR scan findings"
  alarm_actions       = var.alarm_actions
  treat_missing_data  = "notBreaching"
  
  dimensions = {
    RepositoryName = aws_ecr_repository.main.name
    ScanStatus     = "COMPLETE"
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ecr-scan-alarm"
    Type = "CloudWatch Alarm"
  })
}