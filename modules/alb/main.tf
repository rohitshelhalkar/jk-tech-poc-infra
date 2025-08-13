# ALB Module for User Document Management API
# This module creates an Application Load Balancer with proper configuration

# Data sources
data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = "${var.name_prefix}-alb"
  internal           = var.internal
  load_balancer_type = "application"
  security_groups    = var.security_group_ids
  subnets            = var.subnet_ids
  
  # Enable deletion protection for production
  enable_deletion_protection = var.enable_deletion_protection
  
  # Enable cross-zone load balancing
  enable_cross_zone_load_balancing = true
  
  # Access logs
  dynamic "access_logs" {
    for_each = var.enable_access_logs ? [1] : []
    content {
      bucket  = aws_s3_bucket.alb_logs[0].id
      prefix  = "alb-access-logs"
      enabled = true
    }
  }
  
  # Idle timeout
  idle_timeout = var.idle_timeout
  
  # HTTP/2 support
  enable_http2 = var.enable_http2
  
  # WAF association
  enable_waf_fail_open = var.enable_waf_fail_open
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alb"
    Type = "Application Load Balancer"
  })
}

# S3 Bucket for ALB access logs
resource "aws_s3_bucket" "alb_logs" {
  count = var.enable_access_logs ? 1 : 0
  
  bucket = "${var.name_prefix}-alb-access-logs-${random_string.bucket_suffix[0].result}"
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alb-access-logs"
    Type = "S3 Bucket"
  })
}

# Random string for bucket suffix
resource "random_string" "bucket_suffix" {
  count = var.enable_access_logs ? 1 : 0
  
  length  = 8
  special = false
  upper   = false
}

# S3 Bucket versioning
resource "aws_s3_bucket_versioning" "alb_logs" {
  count = var.enable_access_logs ? 1 : 0
  
  bucket = aws_s3_bucket.alb_logs[0].id
  versioning_configuration {
    status = "Enabled"
  }
}

# S3 Bucket encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "alb_logs" {
  count = var.enable_access_logs ? 1 : 0
  
  bucket = aws_s3_bucket.alb_logs[0].id
  
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# S3 Bucket lifecycle configuration
resource "aws_s3_bucket_lifecycle_configuration" "alb_logs" {
  count = var.enable_access_logs ? 1 : 0
  
  bucket = aws_s3_bucket.alb_logs[0].id
  
  rule {
    id     = "delete_old_logs"
    status = "Enabled"
    
    expiration {
      days = var.access_logs_retention_days
    }
    
    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

# S3 Bucket policy for ALB access logs
resource "aws_s3_bucket_policy" "alb_logs" {
  count = var.enable_access_logs ? 1 : 0
  
  bucket = aws_s3_bucket.alb_logs[0].id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = data.aws_elb_service_account.main.arn
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.alb_logs[0].arn}/alb-access-logs/AWSLogs/${data.aws_caller_identity.current.account_id}/*"
      },
      {
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:PutObject"
        Resource = "${aws_s3_bucket.alb_logs[0].arn}/alb-access-logs/AWSLogs/${data.aws_caller_identity.current.account_id}/*"
        Condition = {
          StringEquals = {
            "s3:x-amz-acl" = "bucket-owner-full-control"
          }
        }
      },
      {
        Effect = "Allow"
        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }
        Action   = "s3:GetBucketAcl"
        Resource = aws_s3_bucket.alb_logs[0].arn
      }
    ]
  })
}

# Data source for ELB service account
data "aws_elb_service_account" "main" {}

# HTTPS Listener (primary)
resource "aws_lb_listener" "https" {
  count = var.certificate_arn != "" ? 1 : 0
  
  load_balancer_arn = aws_lb.main.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = var.ssl_policy
  certificate_arn   = var.certificate_arn
  
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-https-listener"
    Type = "ALB Listener"
  })
}

# HTTP Listener (redirect to HTTPS or direct)
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"
  
  default_action {
    type = var.certificate_arn != "" && var.redirect_http_to_https ? "redirect" : "forward"
    
    dynamic "redirect" {
      for_each = var.certificate_arn != "" && var.redirect_http_to_https ? [1] : []
      content {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
    
    dynamic "forward" {
      for_each = var.certificate_arn == "" || !var.redirect_http_to_https ? [1] : []
      content {
        target_group {
          arn    = aws_lb_target_group.main.arn
          weight = 100
        }
      }
    }
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-http-listener"
    Type = "ALB Listener"
  })
}

# Target Group
resource "aws_lb_target_group" "main" {
  name     = "${var.name_prefix}-tg"
  port     = var.health_check_port
  protocol = "HTTP"
  vpc_id   = var.vpc_id
  
  # Target type for ECS Fargate
  target_type = "ip"
  
  # Health check configuration
  health_check {
    enabled             = true
    healthy_threshold   = var.health_check_healthy_threshold
    unhealthy_threshold = var.health_check_unhealthy_threshold
    timeout             = var.health_check_timeout
    interval            = var.health_check_interval
    path                = var.health_check_path
    matcher             = var.health_check_matcher
    port                = "traffic-port"
    protocol            = "HTTP"
  }
  
  # Deregistration delay
  deregistration_delay = var.deregistration_delay
  
  # Connection draining
  slow_start = var.slow_start
  
  # Stickiness (if needed)
  dynamic "stickiness" {
    for_each = var.enable_stickiness ? [1] : []
    content {
      type            = "lb_cookie"
      cookie_duration = var.stickiness_duration
      enabled         = true
    }
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-target-group"
    Type = "ALB Target Group"
  })
  
  lifecycle {
    create_before_destroy = true
  }
}

# Listener Rules for additional routing (if needed)
resource "aws_lb_listener_rule" "health_check" {
  count = var.certificate_arn != "" ? 1 : 0
  
  listener_arn = aws_lb_listener.https[0].arn
  priority     = 100
  
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }
  
  condition {
    path_pattern {
      values = ["/health", "/api/health"]
    }
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-health-check-rule"
    Type = "ALB Listener Rule"
  })
}

# WAF Web ACL Association (if WAF is enabled)
resource "aws_wafv2_web_acl_association" "main" {
  count = var.waf_web_acl_arn != "" ? 1 : 0
  
  resource_arn = aws_lb.main.arn
  web_acl_arn  = var.waf_web_acl_arn
}

# CloudWatch Alarms for ALB monitoring
resource "aws_cloudwatch_metric_alarm" "alb_response_time" {
  count = length(var.alarm_actions) > 0 ? 1 : 0
  
  alarm_name          = "${var.name_prefix}-alb-response-time"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Average"
  threshold           = var.response_time_threshold
  alarm_description   = "This metric monitors ALB response time"
  alarm_actions       = var.alarm_actions
  
  dimensions = {
    LoadBalancer = aws_lb.main.arn_suffix
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alb-response-time-alarm"
    Type = "CloudWatch Alarm"
  })
}

resource "aws_cloudwatch_metric_alarm" "alb_unhealthy_hosts" {
  count = length(var.alarm_actions) > 0 ? 1 : 0
  
  alarm_name          = "${var.name_prefix}-alb-unhealthy-hosts"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Average"
  threshold           = "0"
  alarm_description   = "This metric monitors unhealthy targets"
  alarm_actions       = var.alarm_actions
  
  dimensions = {
    TargetGroup  = aws_lb_target_group.main.arn_suffix
    LoadBalancer = aws_lb.main.arn_suffix
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alb-unhealthy-hosts-alarm"
    Type = "CloudWatch Alarm"
  })
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx_errors" {
  count = length(var.alarm_actions) > 0 ? 1 : 0
  
  alarm_name          = "${var.name_prefix}-alb-5xx-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "HTTPCode_ELB_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = "300"
  statistic           = "Sum"
  threshold           = var.error_5xx_threshold
  alarm_description   = "This metric monitors 5XX errors from ALB"
  alarm_actions       = var.alarm_actions
  treat_missing_data  = "notBreaching"
  
  dimensions = {
    LoadBalancer = aws_lb.main.arn_suffix
  }
  
  tags = merge(var.tags, {
    Name = "${var.name_prefix}-alb-5xx-errors-alarm"
    Type = "CloudWatch Alarm"
  })
}