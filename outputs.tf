# Outputs for User Document Management API Terraform deployment
# These outputs provide important information about the deployed infrastructure

# Application URLs and Endpoints
output "application_url" {
  description = "Application URL"
  value       = var.create_route53_record && var.domain_name != "" ? "https://${var.domain_name}" : "https://${module.alb.load_balancer_dns_name}"
}

output "load_balancer_dns_name" {
  description = "Load balancer DNS name"
  value       = module.alb.load_balancer_dns_name
}

output "load_balancer_url" {
  description = "Load balancer URL"
  value       = "https://${module.alb.load_balancer_dns_name}"
}

output "api_documentation_url" {
  description = "API documentation URL (Swagger)"
  value       = var.create_route53_record && var.domain_name != "" ? "https://${var.domain_name}/api" : "https://${module.alb.load_balancer_dns_name}/api"
}

# Database Information
output "database_endpoint" {
  description = "RDS instance endpoint"
  value       = module.database.db_instance_endpoint
  sensitive   = true
}

output "database_port" {
  description = "RDS instance port"
  value       = module.database.db_instance_port
}

output "database_name" {
  description = "Database name"
  value       = module.database.db_name
}

output "database_connection_string" {
  description = "Database connection string (without password)"
  value       = "postgresql://${var.db_master_username}:****@${module.database.db_instance_endpoint}:${module.database.db_instance_port}/${module.database.db_name}"
  sensitive   = true
}

# Container Registry
output "ecr_repository_url" {
  description = "ECR repository URL"
  value       = module.ecr.repository_url
}

output "ecr_repository_arn" {
  description = "ECR repository ARN"
  value       = module.ecr.repository_arn
}

# ECS Information
output "ecs_cluster_name" {
  description = "ECS cluster name"
  value       = module.ecs.cluster_name
}

output "ecs_cluster_arn" {
  description = "ECS cluster ARN"
  value       = module.ecs.cluster_arn
}

output "ecs_service_name" {
  description = "ECS service name"
  value       = module.ecs.service_name
}

output "ecs_service_arn" {
  description = "ECS service ARN"
  value       = module.ecs.service_arn
}

output "ecs_task_definition_arn" {
  description = "ECS task definition ARN"
  value       = module.ecs.task_definition_arn
}

# File Storage
output "efs_file_system_id" {
  description = "EFS file system ID"
  value       = module.efs.file_system_id
}

output "efs_access_point_id" {
  description = "EFS access point ID"
  value       = module.efs.access_point_id
}

output "efs_mount_target_dns_names" {
  description = "EFS mount target DNS names"
  value       = module.efs.mount_target_dns_names
}

# Network Information
output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "vpc_cidr_block" {
  description = "VPC CIDR block"
  value       = module.vpc.vpc_cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "database_subnet_ids" {
  description = "Database subnet IDs"
  value       = module.vpc.database_subnet_ids
}

output "nat_gateway_ids" {
  description = "NAT Gateway IDs"
  value       = module.vpc.nat_gateway_ids
}

# Security Groups
output "alb_security_group_id" {
  description = "ALB security group ID"
  value       = module.security.alb_security_group_id
}

output "ecs_security_group_id" {
  description = "ECS security group ID"
  value       = module.security.ecs_security_group_id
}

output "database_security_group_id" {
  description = "Database security group ID"
  value       = module.security.database_security_group_id
}

output "efs_security_group_id" {
  description = "EFS security group ID"
  value       = module.security.efs_security_group_id
}

# IAM Roles
output "ecs_execution_role_arn" {
  description = "ECS execution role ARN"
  value       = module.security.ecs_execution_role_arn
}

output "ecs_task_role_arn" {
  description = "ECS task role ARN"
  value       = module.security.ecs_task_role_arn
}

# Load Balancer Information
output "load_balancer_arn" {
  description = "Load balancer ARN"
  value       = module.alb.load_balancer_arn
}

output "load_balancer_zone_id" {
  description = "Load balancer zone ID"
  value       = module.alb.load_balancer_zone_id
}

output "target_group_arn" {
  description = "Target group ARN"
  value       = module.alb.target_group_arn
}

# Monitoring and Logging
output "cloudwatch_log_group_name" {
  description = "CloudWatch log group name"
  value       = "/ecs/${var.project_name}-${var.environment}"
}

output "cloudwatch_log_group_arn" {
  description = "CloudWatch log group ARN"
  value       = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/ecs/${var.project_name}-${var.environment}"
}

# DNS Information (if Route53 is used)
output "route53_record" {
  description = "Route53 DNS record"
  value       = var.create_route53_record ? aws_route53_record.app[0].fqdn : null
}

# Systems Manager Parameters
output "ssm_parameter_names" {
  description = "Systems Manager parameter names"
  value = {
    jwt_secret  = aws_ssm_parameter.jwt_secret.name
    db_password = aws_ssm_parameter.db_password.name
  }
}

# Environment Information
output "environment" {
  description = "Environment name"
  value       = var.environment
}

output "project_name" {
  description = "Project name"
  value       = var.project_name
}

output "aws_region" {
  description = "AWS region"
  value       = data.aws_region.current.name
}

output "aws_account_id" {
  description = "AWS account ID"
  value       = data.aws_caller_identity.current.account_id
}

# Deployment Information
output "deployment_timestamp" {
  description = "Deployment timestamp"
  value       = timestamp()
}

output "terraform_version" {
  description = "Terraform version used for deployment"
  value       = "1.5+"
}

# Cost Estimation Information
output "estimated_monthly_cost" {
  description = "Estimated monthly cost (approximate)"
  value = {
    rds_instance    = var.db_instance_class == "db.t3.micro" ? "$15-25" : "$50-100+"
    ecs_fargate     = var.ecs_desired_capacity == 2 ? "$30-50" : "$60-100+"
    load_balancer   = "$20-25"
    efs_storage     = "$5-15"
    nat_gateway     = var.enable_nat_gateway ? "$45-50" : "$0"
    total_estimate  = "$115-240/month"
  }
}

# Quick Access Commands
output "useful_commands" {
  description = "Useful commands for managing the deployment"
  value = {
    ssh_to_ecs_task = "aws ecs execute-command --cluster ${module.ecs.cluster_name} --task <task-id> --interactive --command '/bin/bash'"
    view_logs       = "aws logs get-log-events --log-group-name /ecs/${var.project_name}-${var.environment} --log-stream-name <stream-name>"
    push_image      = "aws ecr get-login-password --region ${data.aws_region.current.name} | docker login --username AWS --password-stdin ${module.ecr.repository_url}"
    update_service  = "aws ecs update-service --cluster ${module.ecs.cluster_name} --service ${module.ecs.service_name} --force-new-deployment"
  }
}

# Health Check URLs
output "health_check_urls" {
  description = "Health check URLs for monitoring"
  value = {
    application_health = var.create_route53_record && var.domain_name != "" ? "https://${var.domain_name}/api/health" : "https://${module.alb.load_balancer_dns_name}/api/health"
    load_balancer_health = "https://${module.alb.load_balancer_dns_name}/api/health"
    api_documentation = var.create_route53_record && var.domain_name != "" ? "https://${var.domain_name}/api" : "https://${module.alb.load_balancer_dns_name}/api"
  }
}

# Database Migration Command
output "database_migration_command" {
  description = "Command to run database migrations"
  value       = "docker run --rm -e DATABASE_URL='${module.database.db_instance_endpoint}' ${module.ecr.repository_url}:latest npx prisma migrate deploy"
  sensitive   = true
}