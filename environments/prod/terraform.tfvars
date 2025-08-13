# Production Environment Configuration
project_name = "jk-tech-poc"
environment  = "prod"
owner        = "Platform Team"
aws_region   = "us-east-1"

# Network Configuration
vpc_cidr = "10.2.0.0/16"

# Public subnets for load balancer
public_subnets = [
  "10.2.1.0/24",   # us-east-1a
  "10.2.2.0/24",   # us-east-1b
  "10.2.3.0/24"    # us-east-1c
]

# Private subnets for application
private_subnets = [
  "10.2.10.0/24",  # us-east-1a
  "10.2.20.0/24",  # us-east-1b
  "10.2.30.0/24"   # us-east-1c
]

# Database subnets
database_subnets = [
  "10.2.100.0/24", # us-east-1a
  "10.2.200.0/24", # us-east-1b
  "10.2.300.0/24"  # us-east-1c
]

# Enable NAT Gateway for private subnet internet access
enable_nat_gateway = true
enable_vpn_gateway = true

# Security Configuration
allowed_cidr_blocks = [
  "10.0.0.0/8",
  "172.16.0.0/12",
  "192.168.0.0/16"
]

# Database Configuration (Production optimized)
db_engine_version           = "15.4"
db_instance_class          = "db.r5.xlarge"
db_allocated_storage       = 200
db_backup_retention_period = 30
db_backup_window          = "01:00-02:00"
db_maintenance_window     = "sun:02:00-sun:03:00"
multi_az                  = true

# Database Credentials
db_master_username = "postgres"
db_master_password = "ProductionSecurePassword789!"

# EFS Configuration
efs_performance_mode = "generalPurpose"
efs_throughput_mode  = "provisioned"

# ECS Configuration (Production optimized)
ecs_min_capacity     = 3
ecs_max_capacity     = 15
ecs_desired_capacity = 5
ecs_cpu_threshold    = 50
ecs_memory_threshold = 60

# Application Configuration
jwt_secret = "production-jwt-secret-jk-tech-poc-2024-ultra-secure-key"
use_mock_ingest = "false"

# SSL/TLS Configuration
ssl_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"

# DNS Configuration
create_route53_record = true
route53_zone_id      = "Z1234567890ABC"
domain_name          = "api.jktech.com"

# Monitoring Configuration
sns_topic_arn = "arn:aws:sns:us-east-1:123456789012:jk-tech-alerts"

# Container Configuration
container_image_tag = "stable"

# Production optimizations
enable_spot_instances = false
enable_cloudfront   = true
enable_waf         = true
enable_backup_vault = true

# Production-specific overrides
environment_config = {
  enable_monitoring = true
  enable_alerting   = true
  enable_logging    = true
}