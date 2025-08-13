# Development Environment Configuration
project_name = "jk-tech-poc"
environment  = "dev"
owner        = "Development Team"
aws_region   = "us-east-1"

# Network Configuration
vpc_cidr = "10.0.0.0/16"

# Public subnets for load balancer
public_subnets = [
  "10.0.1.0/24",   # us-east-1a
  "10.0.2.0/24"    # us-east-1b
]

# Private subnets for application
private_subnets = [
  "10.0.10.0/24",  # us-east-1a
  "10.0.20.0/24"   # us-east-1b
]

# Database subnets
database_subnets = [
  "10.0.100.0/24", # us-east-1a
  "10.0.200.0/24"  # us-east-1b
]

# Enable NAT Gateway for private subnet internet access
enable_nat_gateway = true
enable_vpn_gateway = false

# Security Configuration
allowed_cidr_blocks = [
  "0.0.0.0/0"
]

# Database Configuration (Development optimized)
db_engine_version           = "15.4"
db_instance_class          = "db.t3.micro"
db_allocated_storage       = 20
db_backup_retention_period = 1
db_backup_window          = "03:00-04:00"
db_maintenance_window     = "sun:04:00-sun:05:00"
multi_az                  = false

# Database Credentials
db_master_username = "postgres"
db_master_password = "DevPassword123!"

# EFS Configuration
efs_performance_mode = "generalPurpose"
efs_throughput_mode  = "bursting"

# ECS Configuration (Development optimized)
ecs_min_capacity     = 1
ecs_max_capacity     = 3
ecs_desired_capacity = 1
ecs_cpu_threshold    = 70
ecs_memory_threshold = 80

# Application Configuration
jwt_secret = "dev-jwt-secret-jk-tech-poc-2024-secure"
use_mock_ingest = "true"

# SSL/TLS Configuration (optional for dev)
ssl_certificate_arn = ""

# DNS Configuration (optional for dev)
create_route53_record = false
route53_zone_id      = ""
domain_name          = ""

# Monitoring Configuration
sns_topic_arn = ""

# Container Configuration
container_image_tag = "latest"

# Cost Optimization for Development
enable_spot_instances = true
enable_cloudfront   = false
enable_waf         = false
enable_backup_vault = false

# Development-specific overrides
environment_config = {
  enable_monitoring = false
}