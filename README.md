# User Document Management API - Terraform Deployment

This Terraform project provides a complete AWS infrastructure deployment for the NestJS User Document Management API.

## Architecture Overview

The infrastructure deploys a highly available, scalable solution with the following components:

### AWS Services Used
- **Amazon ECS Fargate**: Container orchestration for the NestJS application
- **Amazon RDS PostgreSQL**: Managed database with automated backups
- **Amazon EFS**: Shared file storage for document uploads
- **Application Load Balancer**: Load balancing and SSL termination
- **Amazon VPC**: Isolated network environment
- **Amazon ECR**: Container registry for application images
- **AWS Systems Manager**: Parameter store for secrets
- **Amazon CloudWatch**: Monitoring and logging
- **AWS Certificate Manager**: SSL/TLS certificates
- **Amazon Route 53**: DNS management

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                        AWS Infrastructure                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│  ┌─────────────────┐    ┌─────────────────┐                    │
│  │   Route 53      │    │   CloudFront    │                    │
│  │   DNS           │    │   CDN           │                    │
│  └─────────┬───────┘    └─────────┬───────┘                    │
│            │                      │                            │
│            └──────────┬───────────┘                            │
│                       │                                        │
│  ┌─────────────────────┴─────────────────────┐                │
│  │            Application Load Balancer       │                │
│  │                (ALB)                       │                │
│  └─────────┬─────────────────┬─────────────────┘               │
│            │                 │                                 │
│  ┌─────────▼───────┐  ┌─────────▼───────┐                     │
│  │   ECS Fargate   │  │   ECS Fargate   │                     │
│  │   AZ-1a         │  │   AZ-1b         │                     │
│  │  ┌─────────────┐│  │  ┌─────────────┐│                     │
│  │  │ NestJS App  ││  │  │ NestJS App  ││                     │
│  │  │ Container   ││  │  │ Container   ││                     │
│  │  └─────────────┘│  │  └─────────────┘│                     │
│  └─────────┬───────┘  └─────────┬───────┘                     │
│            │                    │                             │
│            └──────┬─────────────┘                             │
│                   │                                           │
│  ┌────────────────▼────────────────┐                         │
│  │              EFS                │                         │
│  │        File Storage             │                         │
│  │       (Document Uploads)        │                         │
│  └─────────────────────────────────┘                         │
│                                                               │
│  ┌─────────────────────────────────┐                         │
│  │           RDS PostgreSQL        │                         │
│  │         Multi-AZ Database       │                         │
│  │     ┌─────────────────────┐     │                         │
│  │     │     Primary DB      │     │                         │
│  │     │      (AZ-1a)        │     │                         │
│  │     └─────────┬───────────┘     │                         │
│  │               │                 │                         │
│  │     ┌─────────▼───────────┐     │                         │
│  │     │     Standby DB      │     │                         │
│  │     │      (AZ-1b)        │     │                         │
│  │     └─────────────────────┘     │                         │
│  └─────────────────────────────────┘                         │
│                                                               │
│  ┌─────────────────────────────────┐                         │
│  │         CloudWatch              │                         │
│  │    Logs & Monitoring            │                         │
│  └─────────────────────────────────┘                         │
│                                                               │
│  ┌─────────────────────────────────┐                         │
│  │         ECR Registry            │                         │
│  │     Container Images            │                         │
│  └─────────────────────────────────┘                         │
│                                                               │
└─────────────────────────────────────────────────────────────────┘
```

## Project Structure

```
terraform-deployment/
├── README.md                    # This file
├── main.tf                      # Main Terraform configuration
├── variables.tf                 # Input variables
├── outputs.tf                   # Output values
├── terraform.tfvars.example     # Example variables file
├── versions.tf                  # Terraform version constraints
├── 
├── modules/                     # Reusable Terraform modules
│   ├── vpc/                     # VPC and networking
│   ├── security/                # Security groups and IAM
│   ├── database/                # RDS PostgreSQL
│   ├── ecs/                     # ECS cluster and services
│   ├── alb/                     # Application Load Balancer
│   ├── efs/                     # Elastic File System
│   ├── ecr/                     # Elastic Container Registry
│   └── monitoring/              # CloudWatch and monitoring
│
├── environments/                # Environment-specific configurations
│   ├── dev/                     # Development environment
│   ├── staging/                 # Staging environment
│   └── prod/                    # Production environment
│
├── scripts/                     # Deployment and utility scripts
│   ├── deploy.sh               # Main deployment script
│   ├── build-and-push.sh       # Docker build and ECR push
│   ├── db-migrate.sh           # Database migration script
│   └── cleanup.sh              # Resource cleanup script
│
└── docs/                        # Documentation
    ├── deployment-guide.md      # Detailed deployment guide
    ├── architecture.md          # Architecture documentation
    └── troubleshooting.md       # Common issues and solutions
```

## Quick Start

### Prerequisites

1. **AWS CLI** configured with appropriate permissions
2. **Terraform** v1.0+ installed
3. **Docker** for building container images
4. **jq** for JSON processing

### Environment Setup

1. **Clone and configure:**
```bash
cd /Users/admin/rohits/jk_poc/terraform-deployment
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your specific values
```

2. **Initialize Terraform:**
```bash
terraform init
```

3. **Deploy infrastructure:**
```bash
# Development environment
./scripts/deploy.sh dev

# Production environment
./scripts/deploy.sh prod
```

## Environment Configuration

### Development Environment
- Single AZ deployment
- Smaller instance sizes
- Development SSL certificates
- Reduced monitoring

### Production Environment
- Multi-AZ deployment
- Production-grade instances
- Advanced monitoring and alerting
- Automated backups and scaling

## Security Features

- **Network Security**: VPC with private subnets, security groups
- **Data Encryption**: Encryption at rest and in transit
- **Access Control**: IAM roles with least privilege
- **Secrets Management**: AWS Systems Manager Parameter Store
- **SSL/TLS**: End-to-end encryption with ACM certificates

## Monitoring and Observability

- **Application Logs**: CloudWatch logs integration
- **Metrics**: Custom CloudWatch metrics
- **Health Checks**: ALB health checks and ECS health monitoring
- **Alerting**: CloudWatch alarms for critical metrics

## Cost Optimization

- **Spot Instances**: Optional spot capacity for ECS tasks
- **Auto Scaling**: Dynamic scaling based on CPU/memory
- **Reserved Instances**: Recommendations for RDS
- **S3 Lifecycle**: Automated log archival

## Deployment Environments

Each environment is isolated and can be deployed independently:

- **dev**: `./environments/dev/`
- **staging**: `./environments/staging/`
- **prod**: `./environments/prod/`

## Common Commands

```bash
# Plan deployment
terraform plan -var-file="environments/dev/terraform.tfvars"

# Apply changes
terraform apply -var-file="environments/dev/terraform.tfvars"

# Destroy infrastructure
terraform destroy -var-file="environments/dev/terraform.tfvars"

# Check outputs
terraform output

# Format code
terraform fmt -recursive
```

## Support and Maintenance

### Regular Tasks
- Monitor CloudWatch dashboards
- Review cost reports
- Update container images
- Database maintenance windows
- Security patching

### Troubleshooting
See `docs/troubleshooting.md` for common issues and solutions.

## Contributing

1. Follow Terraform best practices
2. Use consistent naming conventions
3. Document all variables and outputs
4. Test changes in development first
5. Update documentation as needed