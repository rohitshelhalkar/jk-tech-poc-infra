# User Document Management API - Deployment Guide

This comprehensive guide will walk you through deploying the User Document Management API infrastructure on AWS using Terraform.

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Initial Setup](#initial-setup)
3. [Environment Configuration](#environment-configuration)
4. [Infrastructure Deployment](#infrastructure-deployment)
5. [Application Deployment](#application-deployment)
6. [Post-Deployment Verification](#post-deployment-verification)
7. [Monitoring Setup](#monitoring-setup)
8. [Troubleshooting](#troubleshooting)
9. [Maintenance and Updates](#maintenance-and-updates)

## Prerequisites

### Required Tools

Before starting, ensure you have the following tools installed:

```bash
# Check tool versions
aws --version          # AWS CLI v2.0+
terraform --version    # Terraform v1.5+
docker --version       # Docker 20.0+
jq --version          # jq 1.6+
git --version         # Git 2.0+
```

### AWS Account Setup

1. **AWS Account**: Ensure you have an AWS account with appropriate permissions
2. **IAM User/Role**: Create an IAM user or role with the following policies:
   - `PowerUserAccess` (recommended for deployment)
   - Or custom policy with specific permissions (see [IAM Requirements](#iam-requirements))

3. **AWS CLI Configuration**:
```bash
# Configure AWS CLI
aws configure

# Or use environment variables
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_DEFAULT_REGION="us-west-2"
```

### Domain and SSL Certificate (Optional)

If you want to use a custom domain:

1. **Route 53 Hosted Zone**: Create a hosted zone for your domain
2. **ACM Certificate**: Request an SSL certificate in AWS Certificate Manager
3. **Domain Validation**: Complete domain validation for the certificate

## Initial Setup

### 1. Clone and Prepare the Repository

```bash
# Navigate to the terraform deployment directory
cd /Users/admin/rohits/jk_poc/terraform-deployment

# Make scripts executable
chmod +x scripts/*.sh

# Review the project structure
tree -L 3 .
```

### 2. Create Terraform Backend Resources

Before deploying, create the S3 bucket and DynamoDB table for Terraform state:

```bash
# Set variables
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export AWS_REGION="us-west-2"
export ENVIRONMENT="dev"  # or staging, prod

# Create S3 bucket for Terraform state
aws s3 mb s3://user-doc-api-terraform-state-${ENVIRONMENT}-${AWS_ACCOUNT_ID} --region ${AWS_REGION}

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket user-doc-api-terraform-state-${ENVIRONMENT}-${AWS_ACCOUNT_ID} \
  --versioning-configuration Status=Enabled

# Enable encryption
aws s3api put-bucket-encryption \
  --bucket user-doc-api-terraform-state-${ENVIRONMENT}-${AWS_ACCOUNT_ID} \
  --server-side-encryption-configuration '{
    "Rules": [
      {
        "ApplyServerSideEncryptionByDefault": {
          "SSEAlgorithm": "AES256"
        }
      }
    ]
  }'

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name user-doc-api-terraform-lock-${ENVIRONMENT} \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5 \
  --region ${AWS_REGION}
```

### 3. Create Backend Configuration

```bash
# Create backend configuration file
cat > backend-${ENVIRONMENT}.conf << EOF
bucket         = "user-doc-api-terraform-state-${ENVIRONMENT}-${AWS_ACCOUNT_ID}"
key            = "terraform.tfstate"
region         = "${AWS_REGION}"
encrypt        = true
dynamodb_table = "user-doc-api-terraform-lock-${ENVIRONMENT}"
EOF
```

## Environment Configuration

### 1. Create Environment Directory

```bash
# Create environment-specific directory
mkdir -p environments/${ENVIRONMENT}
```

### 2. Create Environment Variables File

```bash
# Copy example configuration
cp terraform.tfvars.example environments/${ENVIRONMENT}/terraform.tfvars

# Edit the configuration
vim environments/${ENVIRONMENT}/terraform.tfvars
```

### 3. Essential Configuration Values

Edit `environments/${ENVIRONMENT}/terraform.tfvars` with your specific values:

```hcl
# Project Configuration
project_name = "user-doc-api"
environment  = "dev"  # or staging, prod
owner        = "Your Team Name"
aws_region   = "us-west-2"

# Network Configuration
vpc_cidr = "10.0.0.0/16"
public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnets = ["10.0.10.0/24", "10.0.20.0/24"]
database_subnets = ["10.0.100.0/24", "10.0.200.0/24"]

# Security Configuration
allowed_cidr_blocks = ["YOUR.PUBLIC.IP/32"]  # Replace with your IP

# Database Configuration
db_instance_class = "db.t3.micro"  # Adjust for your needs
db_master_username = "postgres"
db_master_password = "YourSecurePassword123!"  # CHANGE THIS!

# Application Configuration
jwt_secret = "your-super-secret-jwt-key-at-least-32-characters-long"  # CHANGE THIS!

# ECS Configuration
ecs_desired_capacity = 2
ecs_min_capacity = 1
ecs_max_capacity = 5

# SSL Certificate (optional)
ssl_certificate_arn = ""  # Add your ACM certificate ARN
create_route53_record = false
domain_name = ""  # Add your domain if using Route 53
```

### 4. Environment-Specific Configurations

#### Development Environment
```hcl
environment = "dev"
db_instance_class = "db.t3.micro"
ecs_desired_capacity = 1
enable_spot_instances = true  # Cost optimization
```

#### Staging Environment
```hcl
environment = "staging"
db_instance_class = "db.t3.small"
ecs_desired_capacity = 2
multi_az = true
```

#### Production Environment
```hcl
environment = "prod"
db_instance_class = "db.r5.large"
ecs_desired_capacity = 3
multi_az = true
deletion_protection = true
enable_backup_vault = true
enable_cloudfront = true
enable_waf = true
```

## Infrastructure Deployment

### 1. Initialize Terraform

```bash
# Initialize Terraform with backend configuration
terraform init -backend-config=backend-${ENVIRONMENT}.conf
```

### 2. Plan the Deployment

```bash
# Run deployment script in plan mode
./scripts/deploy.sh ${ENVIRONMENT} --action plan

# Or use Terraform directly
terraform plan -var-file="environments/${ENVIRONMENT}/terraform.tfvars"
```

### 3. Review the Plan

Carefully review the Terraform plan output. It should show:
- VPC and networking resources
- RDS PostgreSQL database
- ECS cluster and service
- Application Load Balancer
- ECR repository
- EFS file system
- Security groups and IAM roles
- CloudWatch monitoring resources

### 4. Deploy the Infrastructure

```bash
# Deploy using the deployment script
./scripts/deploy.sh ${ENVIRONMENT} --action apply

# Or use Terraform directly (with confirmation)
terraform apply -var-file="environments/${ENVIRONMENT}/terraform.tfvars"
```

### 5. Monitor Deployment Progress

The deployment typically takes 10-15 minutes. Monitor progress in the AWS Console:
- **CloudFormation**: Check stack events
- **ECS**: Monitor cluster and service creation
- **RDS**: Watch database instance creation
- **CloudWatch**: View log groups being created

## Application Deployment

### 1. Build and Push Docker Image

```bash
# Build and push the application image
./scripts/build-and-push.sh ${ENVIRONMENT}

# Or manually:
cd ../jk_tech_backend
docker build -t user-doc-api .

# Get ECR repository URL
ECR_URL=$(terraform output -raw ecr_repository_url)

# Tag and push
docker tag user-doc-api:latest ${ECR_URL}:latest
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_URL}
docker push ${ECR_URL}:latest
```

### 2. Run Database Migrations

```bash
# The deployment script handles this automatically, but you can run manually:
cd ../jk_tech_backend

# Get database connection details
DB_ENDPOINT=$(terraform output -raw database_endpoint)
DB_NAME=$(terraform output -raw database_name)
DATABASE_URL="postgresql://${DB_USERNAME}:${DB_PASSWORD}@${DB_ENDPOINT}:5432/${DB_NAME}"

# Run migrations
docker run --rm -e DATABASE_URL="${DATABASE_URL}" -v $(pwd):/app -w /app node:18-alpine sh -c "npm install && npx prisma migrate deploy && npx prisma db seed"
```

### 3. Update ECS Service

```bash
# Force new deployment to use the latest image
CLUSTER_NAME=$(terraform output -raw ecs_cluster_name)
SERVICE_NAME=$(terraform output -raw ecs_service_name)

aws ecs update-service \
  --cluster ${CLUSTER_NAME} \
  --service ${SERVICE_NAME} \
  --force-new-deployment
```

## Post-Deployment Verification

### 1. Check Application Health

```bash
# Get application URL
APP_URL=$(terraform output -raw application_url)

# Test health endpoint
curl ${APP_URL}/api/health

# Expected response:
# {"status":"ok","timestamp":"2024-01-01T12:00:00.000Z"}
```

### 2. Verify API Documentation

```bash
# Open Swagger UI
open ${APP_URL}/api

# Or test a simple endpoint
curl ${APP_URL}/api/health
```

### 3. Test Authentication

```bash
# Register a test user
curl -X POST ${APP_URL}/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Test User",
    "email": "test@example.com",
    "password": "testpassword123"
  }'

# Login with default admin user
curl -X POST ${APP_URL}/auth/login \
  -H "Content-Type: application/json" \
  -d '{
    "email": "admin@example.com",
    "password": "admin123"
  }'
```

### 4. Verify Database Connectivity

```bash
# Check if the database is accessible (from within VPC)
# This requires a bastion host or VPN connection
```

### 5. Test File Upload

```bash
# Get access token from login response
TOKEN="your-jwt-token-here"

# Test file upload
curl -X POST ${APP_URL}/documents \
  -H "Authorization: Bearer ${TOKEN}" \
  -F "file=@test-document.pdf" \
  -F "title=Test Document" \
  -F "description=Test upload"
```

## Monitoring Setup

### 1. Access CloudWatch Dashboard

```bash
# Get dashboard URL
terraform output -raw cloudwatch_dashboard_url

# Or navigate manually to CloudWatch > Dashboards
```

### 2. Configure SNS Notifications

```bash
# Get SNS topic ARN
SNS_TOPIC=$(terraform output -raw sns_topic_arn)

# Subscribe to email notifications
aws sns subscribe \
  --topic-arn ${SNS_TOPIC} \
  --protocol email \
  --notification-endpoint your-email@example.com

# Confirm subscription via email
```

### 3. Review Alarms

Check the following alarms are properly configured:
- ECS CPU and Memory utilization
- ALB response time and error rates
- RDS CPU, memory, and connections
- Application error rates

### 4. Set Up Log Aggregation

```bash
# Access log streams
aws logs describe-log-streams \
  --log-group-name "/ecs/user-doc-api-${ENVIRONMENT}"

# View recent logs
aws logs tail "/ecs/user-doc-api-${ENVIRONMENT}" --follow
```

## Troubleshooting

### Common Issues

#### 1. ECS Tasks Failing to Start

**Symptoms**: Tasks keep stopping, no healthy targets in ALB

**Solutions**:
```bash
# Check ECS service events
aws ecs describe-services \
  --cluster ${CLUSTER_NAME} \
  --services ${SERVICE_NAME}

# Check task logs
aws logs tail "/ecs/user-doc-api-${ENVIRONMENT}" --follow

# Common causes:
# - Database connection issues
# - Environment variables missing
# - Docker image issues
# - Security group rules
```

#### 2. Database Connection Issues

**Symptoms**: Application can't connect to database

**Solutions**:
```bash
# Check security groups
# Ensure ECS security group can access RDS on port 5432

# Verify database status
aws rds describe-db-instances \
  --db-instance-identifier user-doc-api-${ENVIRONMENT}-database

# Check connection string
echo $DATABASE_URL
```

#### 3. ALB Health Check Failures

**Symptoms**: Targets marked as unhealthy

**Solutions**:
```bash
# Check target group health
aws elbv2 describe-target-health \
  --target-group-arn $(terraform output -raw target_group_arn)

# Verify health check path is accessible
curl ${APP_URL}/api/health

# Check ALB listener rules
```

#### 4. SSL Certificate Issues

**Symptoms**: HTTPS not working, certificate warnings

**Solutions**:
```bash
# Check certificate status
aws acm describe-certificate \
  --certificate-arn ${CERTIFICATE_ARN}

# Verify domain validation
# Ensure DNS records are correct for domain validation
```

### Log Analysis

```bash
# Check application logs for errors
aws logs filter-log-events \
  --log-group-name "/ecs/user-doc-api-${ENVIRONMENT}" \
  --filter-pattern "ERROR"

# Monitor real-time logs
aws logs tail "/ecs/user-doc-api-${ENVIRONMENT}" --follow

# Use CloudWatch Insights for complex queries
```

## Maintenance and Updates

### 1. Application Updates

```bash
# Build and deploy new version
./scripts/build-and-push.sh ${ENVIRONMENT} --tag v1.2.3

# Update ECS service
aws ecs update-service \
  --cluster ${CLUSTER_NAME} \
  --service ${SERVICE_NAME} \
  --force-new-deployment
```

### 2. Infrastructure Updates

```bash
# Update Terraform configurations
vim environments/${ENVIRONMENT}/terraform.tfvars

# Plan and apply changes
./scripts/deploy.sh ${ENVIRONMENT} --action plan
./scripts/deploy.sh ${ENVIRONMENT} --action apply
```

### 3. Database Maintenance

```bash
# Check for available updates
aws rds describe-db-engine-versions \
  --engine postgres \
  --query 'DBEngineVersions[?contains(SupportedFeatureNames, `s3Import`)].EngineVersion'

# Apply minor version updates (during maintenance window)
aws rds modify-db-instance \
  --db-instance-identifier user-doc-api-${ENVIRONMENT}-database \
  --auto-minor-version-upgrade \
  --apply-immediately
```

### 4. Backup and Recovery

```bash
# Create manual database snapshot
aws rds create-db-snapshot \
  --db-instance-identifier user-doc-api-${ENVIRONMENT}-database \
  --db-snapshot-identifier user-doc-api-${ENVIRONMENT}-manual-backup-$(date +%Y%m%d)

# List available backups
aws rds describe-db-snapshots \
  --db-instance-identifier user-doc-api-${ENVIRONMENT}-database
```

### 5. Scaling

```bash
# Scale ECS service
aws ecs update-service \
  --cluster ${CLUSTER_NAME} \
  --service ${SERVICE_NAME} \
  --desired-count 5

# Scale database (requires downtime)
aws rds modify-db-instance \
  --db-instance-identifier user-doc-api-${ENVIRONMENT}-database \
  --db-instance-class db.r5.large \
  --apply-immediately
```

### 6. Cost Optimization

```bash
# Review cost reports
aws ce get-cost-and-usage \
  --time-period Start=2024-01-01,End=2024-01-31 \
  --granularity MONTHLY \
  --metrics BlendedCost

# Consider:
# - Using Spot instances for non-production
# - Scheduling ECS tasks for development
# - RDS reserved instances for production
# - EFS lifecycle policies
```

## Security Best Practices

### 1. Regular Security Updates

- Keep Terraform and provider versions updated
- Regularly update base Docker images
- Apply security patches to the application

### 2. Access Control

- Use least privilege IAM policies
- Rotate database passwords regularly
- Implement MFA for AWS console access

### 3. Network Security

- Regularly review security group rules
- Use VPC Flow Logs for network monitoring
- Consider AWS WAF for additional protection

### 4. Data Protection

- Ensure encryption at rest and in transit
- Regular database backups
- Implement proper log retention policies

## Advanced Configuration

### 1. Multi-Environment Setup

```bash
# Deploy to multiple environments
for env in dev staging prod; do
  ./scripts/deploy.sh $env --action apply
done
```

### 2. Blue-Green Deployments

```bash
# Create new service version
aws ecs create-service \
  --cluster ${CLUSTER_NAME} \
  --service-name ${SERVICE_NAME}-v2 \
  --task-definition ${TASK_DEFINITION}:2

# Switch traffic using ALB weighted routing
```

### 3. Auto Scaling Configuration

```bash
# Configure application auto scaling
aws application-autoscaling register-scalable-target \
  --service-namespace ecs \
  --scalable-dimension ecs:service:DesiredCount \
  --resource-id service/${CLUSTER_NAME}/${SERVICE_NAME} \
  --min-capacity 1 \
  --max-capacity 10
```

This deployment guide provides a comprehensive walkthrough of deploying and managing the User Document Management API infrastructure. Follow the steps in order, and refer to the troubleshooting section for common issues.