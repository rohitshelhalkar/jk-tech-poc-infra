#!/bin/bash

# User Document Management API - Deployment Script
# This script deploys the Terraform infrastructure for the specified environment

set -e  # Exit on any error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BACKEND_APP_DIR="$(cd "$PROJECT_ROOT/../jk_tech_backend" && pwd)"

# Default values
ENVIRONMENT="dev"
ACTION="plan"
AUTO_APPROVE=false
SKIP_BUILD=false
SKIP_DB_MIGRATION=false
FORCE_REPLACE=""
TERRAFORM_WORKSPACE=""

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

# Function to show help
show_help() {
    cat << EOF
User Document Management API - Deployment Script

USAGE:
    $0 [ENVIRONMENT] [OPTIONS]

ENVIRONMENTS:
    dev         Development environment (default)
    staging     Staging environment
    prod        Production environment

OPTIONS:
    -a, --action ACTION        Terraform action: plan, apply, destroy (default: plan)
    --auto-approve            Auto-approve Terraform apply/destroy
    --skip-build             Skip Docker image build and push
    --skip-db-migration      Skip database migration
    --force-replace RESOURCE Force replace a specific resource
    -w, --workspace NAME     Use specific Terraform workspace
    -h, --help               Show this help message

EXAMPLES:
    $0 dev                                    # Plan development deployment
    $0 dev --action apply                     # Deploy to development
    $0 staging --action apply --auto-approve  # Deploy to staging with auto-approve
    $0 prod --action plan                     # Plan production deployment
    $0 dev --action destroy                   # Destroy development infrastructure

PREREQUISITES:
    - AWS CLI configured with appropriate credentials
    - Terraform installed (v1.5+)
    - Docker installed (for building images)
    - jq installed (for JSON processing)

ENVIRONMENT VARIABLES:
    AWS_PROFILE              AWS profile to use
    TF_VAR_db_master_password Database master password
    TF_VAR_jwt_secret        JWT secret for the application

EOF
}

# Function to check prerequisites
check_prerequisites() {
    print_info "Checking prerequisites..."
    
    # Check if AWS CLI is installed and configured
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    # Check AWS credentials
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials are not configured properly."
        exit 1
    fi
    
    # Check if Terraform is installed
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed. Please install it first."
        exit 1
    fi
    
    # Check Terraform version
    local tf_version=$(terraform version -json | jq -r '.terraform_version')
    print_info "Using Terraform version: $tf_version"
    
    # Check if Docker is installed (unless skipping build)
    if [[ "$SKIP_BUILD" == false ]] && ! command -v docker &> /dev/null; then
        print_error "Docker is not installed. Please install it or use --skip-build flag."
        exit 1
    fi
    
    # Check if jq is installed
    if ! command -v jq &> /dev/null; then
        print_error "jq is not installed. Please install it first."
        exit 1
    fi
    
    print_success "All prerequisites are satisfied"
}

# Function to validate environment
validate_environment() {
    case "$ENVIRONMENT" in
        dev|staging|prod)
            print_info "Deploying to environment: $ENVIRONMENT"
            ;;
        *)
            print_error "Invalid environment: $ENVIRONMENT. Must be dev, staging, or prod."
            exit 1
            ;;
    esac
}

# Function to set up environment variables
setup_environment() {
    print_info "Setting up environment variables..."
    
    # Set AWS region (default to us-west-2 if not set)
    export AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-us-west-2}
    export AWS_REGION=${AWS_REGION:-$AWS_DEFAULT_REGION}
    
    # Environment-specific configurations
    case "$ENVIRONMENT" in
        dev)
            export TF_VAR_environment="dev"
            export TF_VAR_db_instance_class="${TF_VAR_db_instance_class:-db.t3.micro}"
            export TF_VAR_ecs_desired_capacity="${TF_VAR_ecs_desired_capacity:-1}"
            ;;
        staging)
            export TF_VAR_environment="staging"
            export TF_VAR_db_instance_class="${TF_VAR_db_instance_class:-db.t3.small}"
            export TF_VAR_ecs_desired_capacity="${TF_VAR_ecs_desired_capacity:-2}"
            ;;
        prod)
            export TF_VAR_environment="prod"
            export TF_VAR_db_instance_class="${TF_VAR_db_instance_class:-db.r5.large}"
            export TF_VAR_ecs_desired_capacity="${TF_VAR_ecs_desired_capacity:-3}"
            export TF_VAR_multi_az="${TF_VAR_multi_az:-true}"
            export TF_VAR_deletion_protection="${TF_VAR_deletion_protection:-true}"
            ;;
    esac
    
    # Check required environment variables
    if [[ -z "$TF_VAR_db_master_password" ]]; then
        print_warning "TF_VAR_db_master_password not set. Using default (not recommended for production)."
        export TF_VAR_db_master_password="DefaultPassword123!"
    fi
    
    if [[ -z "$TF_VAR_jwt_secret" ]]; then
        print_warning "TF_VAR_jwt_secret not set. Generating random secret."
        export TF_VAR_jwt_secret=$(openssl rand -base64 32)
    fi
    
    print_success "Environment variables configured"
}

# Function to initialize Terraform
terraform_init() {
    print_info "Initializing Terraform..."
    
    cd "$PROJECT_ROOT"
    
    # Create backend configuration if it doesn't exist
    local backend_config="backend-${ENVIRONMENT}.conf"
    if [[ ! -f "$backend_config" ]]; then
        print_warning "Backend configuration not found. Creating default configuration."
        cat > "$backend_config" << EOF
bucket         = "user-doc-api-terraform-state-${ENVIRONMENT}-$(aws sts get-caller-identity --query Account --output text)"
key            = "terraform.tfstate"
region         = "${AWS_DEFAULT_REGION}"
encrypt        = true
dynamodb_table = "user-doc-api-terraform-lock-${ENVIRONMENT}"
EOF
        print_info "Created backend configuration: $backend_config"
        print_warning "Please ensure the S3 bucket and DynamoDB table exist before proceeding."
    fi
    
    # Initialize Terraform with backend configuration
    terraform init -backend-config="$backend_config" -reconfigure
    
    # Select or create workspace
    if [[ -n "$TERRAFORM_WORKSPACE" ]]; then
        terraform workspace select "$TERRAFORM_WORKSPACE" || terraform workspace new "$TERRAFORM_WORKSPACE"
    else
        terraform workspace select "$ENVIRONMENT" || terraform workspace new "$ENVIRONMENT"
    fi
    
    print_success "Terraform initialized successfully"
}

# Function to build and push Docker image
build_and_push_image() {
    if [[ "$SKIP_BUILD" == true ]]; then
        print_info "Skipping Docker image build (--skip-build flag set)"
        return 0
    fi
    
    print_info "Building and pushing Docker image..."
    
    # Get ECR repository URL from Terraform output (if available)
    local ecr_url=""
    if terraform output -raw ecr_repository_url &> /dev/null; then
        ecr_url=$(terraform output -raw ecr_repository_url)
    else
        print_warning "ECR repository not yet created. Will build after infrastructure deployment."
        return 0
    fi
    
    # Build and push image
    cd "$BACKEND_APP_DIR"
    
    # Get ECR login token
    aws ecr get-login-password --region "$AWS_DEFAULT_REGION" | docker login --username AWS --password-stdin "$ecr_url"
    
    # Build image with multiple tags
    local image_tag="latest"
    local git_commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
    
    docker build -t "$ecr_url:$image_tag" -t "$ecr_url:$git_commit" .
    
    # Push images
    docker push "$ecr_url:$image_tag"
    docker push "$ecr_url:$git_commit"
    
    cd "$PROJECT_ROOT"
    
    print_success "Docker image built and pushed successfully"
}

# Function to run database migrations
run_db_migration() {
    if [[ "$SKIP_DB_MIGRATION" == true ]]; then
        print_info "Skipping database migration (--skip-db-migration flag set)"
        return 0
    fi
    
    print_info "Running database migrations..."
    
    # Get database connection details from Terraform output
    local db_endpoint=""
    local db_name=""
    if terraform output -raw database_endpoint &> /dev/null; then
        db_endpoint=$(terraform output -raw database_endpoint)
        db_name=$(terraform output -raw database_name)
    else
        print_warning "Database not yet created. Migration will be handled by ECS task."
        return 0
    fi
    
    # Run migration using Docker
    local database_url="postgresql://${TF_VAR_db_master_username:-postgres}:${TF_VAR_db_master_password}@${db_endpoint}:5432/${db_name}"
    
    cd "$BACKEND_APP_DIR"
    
    print_info "Running Prisma migrations..."
    docker run --rm \
        -e DATABASE_URL="$database_url" \
        -v "$(pwd):/app" \
        -w /app \
        node:18-alpine \
        sh -c "npm install && npx prisma migrate deploy && npx prisma db seed"
    
    cd "$PROJECT_ROOT"
    
    print_success "Database migrations completed successfully"
}

# Function to run Terraform
run_terraform() {
    print_info "Running Terraform $ACTION..."
    
    cd "$PROJECT_ROOT"
    
    # Create variables file for environment
    local var_file="environments/${ENVIRONMENT}/terraform.tfvars"
    if [[ ! -f "$var_file" ]]; then
        print_error "Variables file not found: $var_file"
        print_info "Please create the variables file based on terraform.tfvars.example"
        exit 1
    fi
    
    # Common Terraform arguments
    local tf_args=(-var-file="$var_file")
    
    # Add force replace if specified
    if [[ -n "$FORCE_REPLACE" ]]; then
        tf_args+=(-replace="$FORCE_REPLACE")
    fi
    
    case "$ACTION" in
        plan)
            terraform plan "${tf_args[@]}" -out="terraform-${ENVIRONMENT}.tfplan"
            print_success "Terraform plan completed. Review the plan above."
            print_info "To apply the plan, run: $0 $ENVIRONMENT --action apply"
            ;;
        apply)
            if [[ -f "terraform-${ENVIRONMENT}.tfplan" ]]; then
                # Apply existing plan
                if [[ "$AUTO_APPROVE" == true ]]; then
                    terraform apply "terraform-${ENVIRONMENT}.tfplan"
                else
                    print_warning "Applying the existing plan. This will make changes to your infrastructure."
                    read -p "Do you want to continue? (y/N): " -n 1 -r
                    echo
                    if [[ $REPLY =~ ^[Yy]$ ]]; then
                        terraform apply "terraform-${ENVIRONMENT}.tfplan"
                    else
                        print_info "Apply cancelled by user."
                        exit 0
                    fi
                fi
            else
                # Plan and apply
                if [[ "$AUTO_APPROVE" == true ]]; then
                    terraform apply "${tf_args[@]}" -auto-approve
                else
                    terraform apply "${tf_args[@]}"
                fi
            fi
            
            print_success "Terraform apply completed successfully"
            
            # Show important outputs
            print_info "Important outputs:"
            terraform output application_url || true
            terraform output database_endpoint || true
            terraform output ecr_repository_url || true
            ;;
        destroy)
            print_warning "This will destroy all infrastructure in the $ENVIRONMENT environment!"
            
            if [[ "$AUTO_APPROVE" == true ]]; then
                terraform destroy "${tf_args[@]}" -auto-approve
            else
                terraform destroy "${tf_args[@]}"
            fi
            
            print_success "Terraform destroy completed"
            ;;
        *)
            print_error "Invalid action: $ACTION. Must be plan, apply, or destroy."
            exit 1
            ;;
    esac
}

# Function to post-deployment tasks
post_deployment() {
    if [[ "$ACTION" != "apply" ]]; then
        return 0
    fi
    
    print_info "Running post-deployment tasks..."
    
    # Build and push image after infrastructure is ready
    if [[ "$SKIP_BUILD" == false ]]; then
        build_and_push_image
        
        # Update ECS service to use new image
        local cluster_name=$(terraform output -raw ecs_cluster_name)
        local service_name=$(terraform output -raw ecs_service_name)
        
        if [[ -n "$cluster_name" && -n "$service_name" ]]; then
            print_info "Updating ECS service to use new image..."
            aws ecs update-service \
                --cluster "$cluster_name" \
                --service "$service_name" \
                --force-new-deployment \
                --region "$AWS_DEFAULT_REGION"
        fi
    fi
    
    # Run database migrations
    run_db_migration
    
    # Wait for service to be stable
    local cluster_name=$(terraform output -raw ecs_cluster_name)
    local service_name=$(terraform output -raw ecs_service_name)
    
    if [[ -n "$cluster_name" && -n "$service_name" ]]; then
        print_info "Waiting for ECS service to stabilize..."
        aws ecs wait services-stable \
            --cluster "$cluster_name" \
            --services "$service_name" \
            --region "$AWS_DEFAULT_REGION"
        
        print_success "ECS service is stable"
    fi
    
    # Show application URL
    local app_url=$(terraform output -raw application_url)
    if [[ -n "$app_url" ]]; then
        print_success "Application deployed successfully!"
        print_info "Application URL: $app_url"
        print_info "API Documentation: $app_url/api"
        print_info "Health Check: $app_url/api/health"
    fi
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        dev|staging|prod)
            ENVIRONMENT="$1"
            shift
            ;;
        -a|--action)
            ACTION="$2"
            shift 2
            ;;
        --auto-approve)
            AUTO_APPROVE=true
            shift
            ;;
        --skip-build)
            SKIP_BUILD=true
            shift
            ;;
        --skip-db-migration)
            SKIP_DB_MIGRATION=true
            shift
            ;;
        --force-replace)
            FORCE_REPLACE="$2"
            shift 2
            ;;
        -w|--workspace)
            TERRAFORM_WORKSPACE="$2"
            shift 2
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Main execution
main() {
    print_info "Starting deployment for User Document Management API"
    print_info "Environment: $ENVIRONMENT"
    print_info "Action: $ACTION"
    
    check_prerequisites
    validate_environment
    setup_environment
    terraform_init
    run_terraform
    post_deployment
    
    print_success "Deployment script completed successfully!"
}

# Execute main function
main "$@"