# Staging Environment Configuration
project_name = "jk-tech-poc"
environment  = "staging"
owner        = "QA Team"
aws_region   = "us-east-1"

# Network Configuration
vpc_cidr = "10.1.0.0/16"

# Public subnets for load balancer
public_subnets = [
  "10.1.1.0/24",   # us-east-1a
  "10.1.2.0/24"    # us-east-1b
]

# Private subnets for application
private_subnets = [
  "10.1.10.0/24",  # us-east-1a
  "10.1.20.0/24"   # us-east-1b
]

# Database subnets
database_subnets = [
  "10.1.100.0/24", # us-east-1a
  "10.1.200.0/24"  # us-east-1b
]

# Enable NAT Gateway for private subnet internet access
enable_nat_gateway = true
enable_vpn_gateway = false

# Security Configuration
allowed_cidr_blocks = [
  "10.0.0.0/8",
  "172.16.0.0/12"
]

# Database Configuration (Staging optimized)
db_engine_version           = "15.4"
db_instance_class          = "db.t3.small"
db_allocated_storage       = 50
db_backup_retention_period = 7
db_backup_window          = "02:00-03:00"
db_maintenance_window     = "sun:03:00-sun:04:00"
multi_az                  = true

# Database Credentials
db_master_username = "postgres"
db_master_password = "StagingPassword456!"

# EFS Configuration
efs_performance_mode = "generalPurpose"
efs_throughput_mode  = "provisioned"

# ECS Configuration (Staging optimized)
ecs_min_capacity     = 2
ecs_max_capacity     = 6
ecs_desired_capacity = 2
ecs_cpu_threshold    = 60
ecs_memory_threshold = 70

# Application Configuration
jwt_secret = "staging-jwt-secret-jk-tech-poc-2024-secure-key"
use_mock_ingest = "false"

# SSL/TLS Configuration
ssl_certificate_arn = ""

# DNS Configuration
create_route53_record = true
route53_zone_id      = ""
domain_name          = "staging-api.jktech.com"

# Monitoring Configuration
sns_topic_arn = ""

# Container Configuration
container_image_tag = "staging"

# Staging optimizations
enable_spot_instances = false
enable_cloudfront   = true
enable_waf         = true
enable_backup_vault = true

# Staging-specific overrides
environment_config = {
  enable_monitoring = true
}