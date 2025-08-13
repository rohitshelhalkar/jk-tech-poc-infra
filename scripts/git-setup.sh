#!/bin/bash

# Git Setup and Commit Script
# This script sets up git and creates logical commits for the infrastructure project

set -e

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Git configuration
GIT_USER_NAME="rohitshelhalkar"
GIT_USER_EMAIL="rohitshelhalkar17@gmail.com"
REPO_URL="https://github.com/rohitshelhalkar/jk-tech-poc-infra.git"

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Function to print colored output
print_message() {
    local color=$1
    local message=$2
    echo -e "${color}[$(date +'%Y-%m-%d %H:%M:%S')] ${message}${NC}"
}

print_error() {
    print_message "$RED" "ERROR: $1" >&2
}

print_success() {
    print_message "$GREEN" "SUCCESS: $1"
}

print_warning() {
    print_message "$YELLOW" "WARNING: $1"
}

print_info() {
    print_message "$BLUE" "INFO: $1"
}

# Function to setup git configuration
setup_git_config() {
    print_info "Setting up Git configuration..."
    
    cd "$PROJECT_ROOT"
    
    # Check if git is initialized
    if [[ ! -d ".git" ]]; then
        print_info "Initializing Git repository..."
        git init
    fi
    
    # Set git configuration
    git config user.name "$GIT_USER_NAME"
    git config user.email "$GIT_USER_EMAIL"
    
    # Set remote origin if not exists
    if ! git remote get-url origin &> /dev/null; then
        print_info "Adding remote origin..."
        git remote add origin "$REPO_URL"
    else
        print_info "Remote origin already exists"
    fi
    
    print_success "Git configuration completed"
}

# Function to create logical commits
create_logical_commits() {
    print_info "Creating logical commits for infrastructure components..."
    
    cd "$PROJECT_ROOT"
    
    # Check git status
    print_info "Current git status:"
    git status --porcelain
    
    # Commit 1: Core Terraform configuration
    print_info "Commit 1: Core Terraform configuration and project structure"
    git add main.tf variables.tf outputs.tf versions.tf terraform.tfvars.example .gitignore
    git commit -m "feat: add core Terraform configuration and project structure

- Add main.tf with complete infrastructure orchestration
- Add comprehensive variables.tf with validation rules
- Add detailed outputs.tf for all infrastructure components
- Add versions.tf with provider version constraints
- Add terraform.tfvars.example with environment examples
- Add .gitignore for Terraform and security files

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 2: VPC and Networking module
    print_info "Commit 2: VPC and networking infrastructure"
    git add modules/vpc/
    git commit -m "feat: add VPC and networking infrastructure module

- Implement comprehensive VPC module with multi-AZ support
- Add public, private, and database subnets
- Configure NAT gateways for private subnet internet access
- Add VPC Flow Logs for network monitoring
- Include VPC endpoints for cost optimization
- Support for VPN gateway integration

Features:
- Multi-AZ deployment for high availability
- Configurable CIDR blocks and subnet sizing
- Optional VPC endpoints for AWS services
- Comprehensive tagging and naming conventions

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 3: Security module
    print_info "Commit 3: Security groups and IAM roles"
    git add modules/security/
    git commit -m "feat: add security groups and IAM roles module

- Implement comprehensive security groups for all components
- Add ALB, ECS, RDS, and EFS security groups
- Create IAM roles for ECS task execution and application
- Add auto-scaling and CloudWatch Events roles
- Optional WAF Web ACL for application protection
- Security group rules follow least privilege principle

Security Features:
- Network isolation with security groups
- IAM roles with minimal required permissions
- Optional WAF protection against common attacks
- Support for cross-account access policies

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 4: Database module
    print_info "Commit 4: RDS PostgreSQL database infrastructure"
    git add modules/database/
    git commit -m "feat: add RDS PostgreSQL database infrastructure module

- Implement production-ready PostgreSQL database
- Add Multi-AZ support for high availability
- Configure automated backups and maintenance windows
- Add parameter groups for performance optimization
- Include enhanced monitoring and Performance Insights
- Support for read replicas and encryption

Database Features:
- Automated backups with configurable retention
- Multi-AZ deployment for production environments
- Custom parameter groups for PostgreSQL optimization
- CloudWatch monitoring and alerting
- KMS encryption for data at rest
- Optional read replica for scaling read workloads

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 5: EFS module
    print_info "Commit 5: EFS file storage system"
    git add modules/efs/
    git commit -m "feat: add EFS file storage system module

- Implement Elastic File System for shared document storage
- Add access points for secure file access
- Configure backup policies and lifecycle management
- Include encryption at rest and in transit
- Add CloudWatch monitoring and alerting
- Support for replication across regions

EFS Features:
- Shared file storage across multiple AZ
- Access points for secure application integration
- Automatic backups and lifecycle policies
- Encryption in transit and at rest
- Performance monitoring and alerting
- Optional regional replication for disaster recovery

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 6: ECR module
    print_info "Commit 6: Container registry infrastructure"
    git add modules/ecr/
    git commit -m "feat: add ECR container registry module

- Implement Elastic Container Registry for Docker images
- Add image scanning and vulnerability detection
- Configure lifecycle policies for image management
- Include cross-account access policies
- Add CloudWatch monitoring and EventBridge integration
- Support for image signing and compliance

ECR Features:
- Automated image vulnerability scanning
- Lifecycle policies for cost optimization
- Cross-account access for CI/CD pipelines
- Image immutability options for security
- CloudWatch metrics and EventBridge notifications
- Integration with CodeBuild for automated builds

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 7: ALB module
    print_info "Commit 7: Application Load Balancer infrastructure"
    git add modules/alb/
    git commit -m "feat: add Application Load Balancer module

- Implement highly available Application Load Balancer
- Add SSL/TLS termination with ACM certificates
- Configure health checks and target groups
- Include access logging to S3
- Add CloudWatch monitoring and alerting
- Support for WAF integration and security headers

ALB Features:
- Multi-AZ load balancing for high availability
- SSL/TLS termination with automatic certificate management
- Health checks with configurable parameters
- Access logging for compliance and debugging
- Integration with AWS WAF for security
- Automatic HTTP to HTTPS redirection

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 8: ECS module
    print_info "Commit 8: ECS container orchestration platform"
    git add modules/ecs/
    git commit -m "feat: add ECS container orchestration module

- Implement ECS Fargate cluster for serverless containers
- Add auto-scaling based on CPU/memory metrics
- Configure service discovery and load balancer integration
- Include CloudWatch logging and monitoring
- Add support for spot instances for cost optimization
- Configure health checks and deployment strategies

ECS Features:
- Serverless container orchestration with Fargate
- Auto-scaling policies for cost and performance optimization
- Integration with ALB for load balancing
- EFS integration for persistent file storage
- CloudWatch logs aggregation and monitoring
- Blue-green deployment support

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 9: Monitoring module
    print_info "Commit 9: Comprehensive monitoring and alerting"
    git add modules/monitoring/
    git commit -m "feat: add comprehensive monitoring and alerting module

- Implement CloudWatch dashboards for all components
- Add comprehensive alerting for all infrastructure layers
- Configure log aggregation and analysis
- Include custom metrics and log filters
- Add CloudWatch Insights queries for troubleshooting
- Create composite alarms for overall health monitoring

Monitoring Features:
- Real-time dashboards for all infrastructure components
- Proactive alerting for performance and availability issues
- Log aggregation and structured logging
- Custom application metrics and business KPIs
- CloudWatch Insights for advanced log analysis
- SNS integration for alert notifications

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 10: Environment configurations
    print_info "Commit 10: Environment-specific configurations"
    git add environments/
    git commit -m "feat: add environment-specific configurations

- Add development environment with cost-optimized settings
- Add staging environment with production-like configuration
- Add production environment with full high-availability setup
- Include environment-specific variable examples
- Configure different scaling and backup policies per environment

Environment Features:
- Development: Single AZ, smaller instances, cost optimization
- Staging: Multi-AZ, production-like setup for testing
- Production: Full HA, enhanced monitoring, backup policies
- Environment-specific security and compliance settings
- Configurable scaling policies per environment

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 11: Deployment and utility scripts
    print_info "Commit 11: Deployment automation and utility scripts"
    git add scripts/
    git commit -m "feat: add deployment automation and utility scripts

- Add comprehensive deployment script with environment support
- Add Docker build and ECR push automation
- Add database migration management script
- Add infrastructure cleanup and destruction script
- Include error handling and logging for all scripts
- Add help documentation and usage examples

Script Features:
- One-command deployment for all environments
- Automated Docker image building and pushing
- Database migration and seeding automation
- Safe infrastructure cleanup with backups
- Comprehensive error handling and validation
- Progress tracking and detailed logging

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    # Commit 12: Documentation
    print_info "Commit 12: Comprehensive project documentation"
    git add docs/ README.md
    git commit -m "docs: add comprehensive deployment and architecture documentation

- Add detailed deployment guide with step-by-step instructions
- Update README with project overview and quick start
- Include troubleshooting guide for common issues
- Add architecture diagrams and component descriptions
- Document security best practices and compliance
- Include cost optimization and maintenance guidelines

Documentation Features:
- Complete deployment guide from setup to production
- Architecture diagrams and component relationships
- Troubleshooting guide for common deployment issues
- Security best practices and compliance guidelines
- Cost optimization strategies and recommendations
- Maintenance and update procedures

🚀 Generated with [Claude Code](https://claude.ai/code)

Co-Authored-By: Claude <noreply@anthropic.com>"

    print_success "All logical commits created successfully!"
}

# Function to push to remote repository
push_to_remote() {
    print_info "Pushing commits to remote repository..."
    
    cd "$PROJECT_ROOT"
    
    # Check if we have commits to push
    if git diff --quiet HEAD..origin/main 2>/dev/null; then
        print_warning "No commits to push"
        return 0
    fi
    
    # Push to remote
    print_info "Pushing to origin/main..."
    git push -u origin main
    
    print_success "Commits pushed successfully to $REPO_URL"
}

# Function to show repository status
show_repository_status() {
    print_info "Repository Status Summary:"
    
    cd "$PROJECT_ROOT"
    
    echo ""
    print_info "Git Status:"
    git status --short
    
    echo ""
    print_info "Recent Commits:"
    git log --oneline -10
    
    echo ""
    print_info "Remote Repository:"
    git remote -v
    
    echo ""
    print_success "Repository setup completed successfully!"
    print_info "Repository URL: $REPO_URL"
    print_info "Total commits: $(git rev-list --count HEAD)"
}

# Main execution
main() {
    print_info "Starting Git setup and commit process..."
    print_info "Repository: $REPO_URL"
    print_info "User: $GIT_USER_NAME <$GIT_USER_EMAIL>"
    
    setup_git_config
    create_logical_commits
    push_to_remote
    show_repository_status
    
    print_success "Git setup and commits completed successfully!"
    print_info "Your infrastructure code is now available at: $REPO_URL"
}

# Execute main function
main "$@"