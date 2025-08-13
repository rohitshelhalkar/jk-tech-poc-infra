# Main Terraform configuration for User Document Management API
# This file orchestrates all the infrastructure components

terraform {
  required_version = ">= 1.0"
  
  # Configure backend for state management
  backend "s3" {
    # These values should be set via terraform init -backend-config
    # bucket         = "your-terraform-state-bucket"
    # key            = "user-doc-api/terraform.tfstate"
    # region         = "us-west-2"
    # encrypt        = true
    # dynamodb_table = "terraform-state-lock"
  }
}

# Local variables for common configurations
locals {
  name_prefix = "${var.project_name}-${var.environment}"
  
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
    Owner       = var.owner
    CreatedAt   = formatdate("YYYY-MM-DD", timestamp())
  }
  
  # Application specific configurations
  app_port = 3000
  
  # Database configuration
  db_name = "userdb"
  
  # Container configurations
  app_cpu    = var.environment == "prod" ? 1024 : 512
  app_memory = var.environment == "prod" ? 2048 : 1024
}

# Data sources for existing AWS resources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
data "aws_availability_zones" "available" {
  state = "available"
}

# VPC and Networking Module
module "vpc" {
  source = "./modules/vpc"
  
  name_prefix        = local.name_prefix
  vpc_cidr          = var.vpc_cidr
  availability_zones = data.aws_availability_zones.available.names
  public_subnets    = var.public_subnets
  private_subnets   = var.private_subnets
  database_subnets  = var.database_subnets
  
  enable_nat_gateway = var.enable_nat_gateway
  enable_vpn_gateway = var.enable_vpn_gateway
  enable_dns_hostnames = true
  enable_dns_support   = true
  
  tags = local.common_tags
}

# Security Groups and IAM Module
module "security" {
  source = "./modules/security"
  
  name_prefix = local.name_prefix
  vpc_id      = module.vpc.vpc_id
  app_port    = local.app_port
  
  # CIDR blocks for access control
  allowed_cidr_blocks = var.allowed_cidr_blocks
  
  tags = local.common_tags
}

# RDS PostgreSQL Database Module
module "database" {
  source = "./modules/database"
  
  name_prefix = local.name_prefix
  db_name     = local.db_name
  
  # Database configuration
  engine_version    = var.db_engine_version
  instance_class   = var.db_instance_class
  allocated_storage = var.db_allocated_storage
  storage_encrypted = true
  
  # Network configuration
  vpc_id               = module.vpc.vpc_id
  subnet_ids          = module.vpc.database_subnet_ids
  vpc_security_group_ids = [module.security.database_security_group_id]
  
  # Backup and maintenance
  backup_retention_period = var.db_backup_retention_period
  backup_window          = var.db_backup_window
  maintenance_window     = var.db_maintenance_window
  
  # Multi-AZ for production
  multi_az = var.environment == "prod" ? true : false
  
  # Performance monitoring
  performance_insights_enabled = var.environment == "prod" ? true : false
  monitoring_interval = var.environment == "prod" ? 60 : 0
  
  # Database credentials
  master_username = var.db_master_username
  master_password = var.db_master_password
  
  tags = local.common_tags
}

# Elastic File System (EFS) Module
module "efs" {
  source = "./modules/efs"
  
  name_prefix = local.name_prefix
  vpc_id      = module.vpc.vpc_id
  subnet_ids  = module.vpc.private_subnet_ids
  
  # Security configuration
  security_group_ids = [module.security.efs_security_group_id]
  
  # Performance and throughput
  performance_mode = var.efs_performance_mode
  throughput_mode  = var.efs_throughput_mode
  
  # Encryption
  encrypted = true
  
  tags = local.common_tags
}

# Elastic Container Registry (ECR) Module
module "ecr" {
  source = "./modules/ecr"
  
  name_prefix = local.name_prefix
  
  # Repository configuration
  repository_name = "${var.project_name}-app"
  
  # Image scanning and lifecycle
  image_scanning_enabled = true
  lifecycle_policy_enabled = true
  
  tags = local.common_tags
}

# Application Load Balancer Module
module "alb" {
  source = "./modules/alb"
  
  name_prefix = local.name_prefix
  vpc_id      = module.vpc.vpc_id
  subnet_ids  = module.vpc.public_subnet_ids
  
  # Security configuration
  security_group_ids = [module.security.alb_security_group_id]
  
  # SSL/TLS configuration
  certificate_arn = var.ssl_certificate_arn
  
  # Health check configuration
  health_check_path = "/api/health"
  health_check_port = local.app_port
  
  tags = local.common_tags
}

# ECS Cluster and Service Module
module "ecs" {
  source = "./modules/ecs"
  
  name_prefix = local.name_prefix
  
  # Cluster configuration
  cluster_name = "${local.name_prefix}-cluster"
  
  # Service configuration
  service_name = "${local.name_prefix}-service"
  task_family  = "${local.name_prefix}-task"
  
  # Container configuration
  container_image = "${module.ecr.repository_url}:latest"
  container_port  = local.app_port
  cpu             = local.app_cpu
  memory          = local.app_memory
  
  # Network configuration
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  security_group_ids  = [module.security.ecs_security_group_id]
  
  # Load balancer integration
  target_group_arn = module.alb.target_group_arn
  
  # EFS integration
  efs_file_system_id = module.efs.file_system_id
  efs_access_point_id = module.efs.access_point_id
  
  # Auto scaling configuration
  min_capacity     = var.ecs_min_capacity
  max_capacity     = var.ecs_max_capacity
  desired_capacity = var.ecs_desired_capacity
  
  # Scaling triggers
  cpu_threshold    = var.ecs_cpu_threshold
  memory_threshold = var.ecs_memory_threshold
  
  # Environment variables
  environment_variables = {
    NODE_ENV         = var.environment
    PORT             = tostring(local.app_port)
    DATABASE_URL     = "postgresql://${var.db_master_username}:${var.db_master_password}@${module.database.db_instance_endpoint}:5432/${local.db_name}"
    JWT_SECRET       = var.jwt_secret
    USE_MOCK_INGEST  = var.use_mock_ingest
  }
  
  # Task execution role
  execution_role_arn = module.security.ecs_execution_role_arn
  task_role_arn     = module.security.ecs_task_role_arn
  
  # Logging configuration
  log_group_name = "/ecs/${local.name_prefix}"
  
  tags = local.common_tags
  
  depends_on = [
    module.database,
    module.efs,
    module.alb
  ]
}

# Monitoring and Logging Module
module "monitoring" {
  source = "./modules/monitoring"
  
  name_prefix = local.name_prefix
  
  # ECS monitoring
  cluster_name = module.ecs.cluster_name
  service_name = module.ecs.service_name
  
  # Database monitoring
  db_instance_id = module.database.db_instance_id
  
  # Load balancer monitoring
  load_balancer_arn_suffix = module.alb.load_balancer_arn_suffix
  target_group_arn_suffix  = module.alb.target_group_arn_suffix
  
  # SNS topic for alerts
  sns_topic_arn = var.sns_topic_arn
  
  # Thresholds for alerting
  cpu_threshold_high    = 80
  memory_threshold_high = 80
  db_cpu_threshold_high = 80
  
  tags = local.common_tags
}

# Route 53 DNS (optional)
resource "aws_route53_record" "app" {
  count = var.create_route53_record ? 1 : 0
  
  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "A"
  
  alias {
    name                   = module.alb.load_balancer_dns_name
    zone_id                = module.alb.load_balancer_zone_id
    evaluate_target_health = true
  }
}

# Systems Manager Parameters for secrets
resource "aws_ssm_parameter" "jwt_secret" {
  name  = "/${local.name_prefix}/jwt-secret"
  type  = "SecureString"
  value = var.jwt_secret
  
  tags = local.common_tags
}

resource "aws_ssm_parameter" "db_password" {
  name  = "/${local.name_prefix}/db-password"
  type  = "SecureString"
  value = var.db_master_password
  
  tags = local.common_tags
}