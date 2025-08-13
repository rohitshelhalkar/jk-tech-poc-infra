#!/bin/bash

# Cleanup Script for User Document Management API Infrastructure
# This script safely destroys Terraform infrastructure

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Default values
ENVIRONMENT="dev"
FORCE_DESTROY=false
BACKUP_BEFORE_DESTROY=true
SKIP_CONFIRMATION=false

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

# Function to show help
show_help() {
    cat << EOF
Infrastructure Cleanup Script

USAGE:
    $0 [ENVIRONMENT] [OPTIONS]

ENVIRONMENTS:
    dev         Development environment (default)
    staging     Staging environment
    prod        Production environment

OPTIONS:
    --force                 Force destroy without confirmation
    --no-backup             Skip database backup before destroy
    --skip-confirmation     Skip all confirmations (dangerous!)
    -h, --help              Show this help message

EXAMPLES:
    $0 dev                                # Destroy development infrastructure
    $0 staging --force                    # Force destroy staging (with backup)
    $0 prod --no-backup --force           # Force destroy production without backup

WARNING:
    This script will PERMANENTLY DESTROY all infrastructure!
    - All data will be lost unless backed up
    - DNS records will be removed
    - SSL certificates will remain (manual cleanup needed)
    - S3 buckets may need manual cleanup if versioning is enabled

PREREQUISITES:
    - AWS CLI configured with appropriate permissions
    - Terraform initialized and state available
    - Sufficient permissions to destroy all resources

EOF
}

# Function to validate environment
validate_environment() {
    case "$ENVIRONMENT" in
        dev|staging|prod)
            print_info "Environment: $ENVIRONMENT"
            ;;
        *)
            print_error "Invalid environment: $ENVIRONMENT. Must be dev, staging, or prod."
            exit 1
            ;;
    esac
}

# Function to check prerequisites
check_prerequisites() {
    print_info "Checking prerequisites..."
    
    # Check if AWS CLI is available and configured
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials are not configured properly."
        exit 1
    fi
    
    # Check if Terraform is available
    if ! command -v terraform &> /dev/null; then
        print_error "Terraform is not installed. Please install it first."
        exit 1
    fi
    
    # Check if we're in the right directory
    if [[ ! -f "$PROJECT_ROOT/main.tf" ]]; then
        print_error "Not in a Terraform project directory. Expected: $PROJECT_ROOT/main.tf"
        exit 1
    fi
    
    print_success "All prerequisites are satisfied"
}

# Function to create database backup
create_database_backup() {
    if [[ "$BACKUP_BEFORE_DESTROY" == false ]]; then
        print_info "Skipping database backup (--no-backup flag set)"
        return 0
    fi
    
    print_info "Creating database backup before destruction..."
    
    cd "$PROJECT_ROOT"
    
    # Check if database exists
    local db_instance_id=""
    if terraform output -raw db_instance_id &> /dev/null; then
        db_instance_id=$(terraform output -raw db_instance_id)
    else
        print_warning "Database not found in Terraform state. Skipping backup."
        return 0
    fi
    
    # Create snapshot
    local backup_identifier="${db_instance_id}-final-backup-$(date +%Y%m%d%H%M%S)"
    
    print_info "Creating database snapshot: $backup_identifier"
    
    aws rds create-db-snapshot \
        --db-instance-identifier "$db_instance_id" \
        --db-snapshot-identifier "$backup_identifier" \
        --region "${AWS_DEFAULT_REGION:-us-west-2}"
    
    # Wait for snapshot to be available
    print_info "Waiting for snapshot to complete..."
    aws rds wait db-snapshot-completed \
        --db-snapshot-identifier "$backup_identifier" \
        --region "${AWS_DEFAULT_REGION:-us-west-2}"
    
    print_success "Database backup created: $backup_identifier"
}

# Function to backup important outputs
backup_terraform_outputs() {
    print_info "Backing up Terraform outputs..."
    
    cd "$PROJECT_ROOT"
    
    local outputs_file="${ENVIRONMENT}-terraform-outputs-$(date +%Y%m%d%H%M%S).json"
    
    if terraform output -json > "$outputs_file" 2>/dev/null; then
        print_success "Terraform outputs saved to: $outputs_file"
    else
        print_warning "Failed to save Terraform outputs"
    fi
}

# Function to check for protected resources
check_protected_resources() {
    print_info "Checking for protected resources..."
    
    cd "$PROJECT_ROOT"
    
    # Check for deletion protection
    local protected_resources=()
    
    # Check RDS deletion protection
    if terraform show -json | jq -r '.values.root_module.resources[]? | select(.type=="aws_db_instance") | .values.deletion_protection' | grep -q true; then
        protected_resources+=("RDS Database (deletion protection enabled)")
    fi
    
    # Check S3 bucket versioning
    if terraform show -json | jq -r '.values.root_module.resources[]? | select(.type=="aws_s3_bucket_versioning") | .values.versioning_configuration[].status' | grep -q Enabled; then
        protected_resources+=("S3 Buckets (versioning enabled - may require manual cleanup)")
    fi
    
    if [[ ${#protected_resources[@]} -gt 0 ]]; then
        print_warning "Found protected resources that may require manual intervention:"
        for resource in "${protected_resources[@]}"; do
            print_warning "  - $resource"
        done
        
        if [[ "$FORCE_DESTROY" == false ]]; then
            print_error "Protected resources found. Use --force to override protection."
            exit 1
        fi
    fi
}

# Function to show destroy plan
show_destroy_plan() {
    print_info "Generating destroy plan..."
    
    cd "$PROJECT_ROOT"
    
    local var_file="environments/${ENVIRONMENT}/terraform.tfvars"
    if [[ ! -f "$var_file" ]]; then
        print_error "Variables file not found: $var_file"
        exit 1
    fi
    
    terraform plan -destroy -var-file="$var_file" -out="destroy-${ENVIRONMENT}.tfplan"
    
    print_warning "Review the destroy plan above carefully!"
}

# Function to get user confirmation
get_confirmation() {
    if [[ "$SKIP_CONFIRMATION" == true ]]; then
        print_warning "Skipping confirmation (--skip-confirmation flag set)"
        return 0
    fi
    
    print_warning "This will PERMANENTLY DESTROY all infrastructure in the $ENVIRONMENT environment!"
    print_warning "The following will be deleted:"
    echo "  - ECS cluster and all running tasks"
    echo "  - RDS database and all data"
    echo "  - Load balancer and target groups"
    echo "  - VPC and all networking components"
    echo "  - EFS file system and all files"
    echo "  - CloudWatch logs and metrics"
    echo "  - ECR repository (images will be preserved)"
    echo ""
    
    read -p "Are you absolutely sure you want to continue? (type 'destroy' to confirm): " confirmation
    
    if [[ "$confirmation" != "destroy" ]]; then
        print_info "Destruction cancelled by user."
        exit 0
    fi
    
    # Additional confirmation for production
    if [[ "$ENVIRONMENT" == "prod" ]]; then
        print_warning "PRODUCTION ENVIRONMENT DESTRUCTION!"
        read -p "This is PRODUCTION! Type 'DESTROY PRODUCTION' to confirm: " prod_confirmation
        
        if [[ "$prod_confirmation" != "DESTROY PRODUCTION" ]]; then
            print_info "Production destruction cancelled."
            exit 0
        fi
    fi
}

# Function to disable deletion protection
disable_deletion_protection() {
    if [[ "$FORCE_DESTROY" == false ]]; then
        return 0
    fi
    
    print_info "Disabling deletion protection for protected resources..."
    
    cd "$PROJECT_ROOT"
    
    # Disable RDS deletion protection
    local db_instance_id=""
    if terraform output -raw db_instance_id &> /dev/null; then
        db_instance_id=$(terraform output -raw db_instance_id)
        
        print_info "Disabling RDS deletion protection for: $db_instance_id"
        aws rds modify-db-instance \
            --db-instance-identifier "$db_instance_id" \
            --no-deletion-protection \
            --apply-immediately \
            --region "${AWS_DEFAULT_REGION:-us-west-2}" || true
        
        # Wait for modification to complete
        print_info "Waiting for RDS modification to complete..."
        aws rds wait db-instance-available \
            --db-instance-identifier "$db_instance_id" \
            --region "${AWS_DEFAULT_REGION:-us-west-2}" || true
    fi
}

# Function to destroy infrastructure
destroy_infrastructure() {
    print_info "Destroying infrastructure..."
    
    cd "$PROJECT_ROOT"
    
    local var_file="environments/${ENVIRONMENT}/terraform.tfvars"
    
    # Apply the destroy plan
    if [[ -f "destroy-${ENVIRONMENT}.tfplan" ]]; then
        terraform apply "destroy-${ENVIRONMENT}.tfplan"
    else
        # Fallback to direct destroy
        terraform destroy -var-file="$var_file" -auto-approve
    fi
    
    print_success "Infrastructure destroyed successfully"
}

# Function to cleanup remaining resources
cleanup_remaining_resources() {
    print_info "Checking for remaining resources to cleanup..."
    
    # List any remaining snapshots
    local snapshots=$(aws rds describe-db-snapshots \
        --query "DBSnapshots[?contains(DBSnapshotIdentifier, '${ENVIRONMENT}')].DBSnapshotIdentifier" \
        --output text \
        --region "${AWS_DEFAULT_REGION:-us-west-2}" 2>/dev/null || echo "")
    
    if [[ -n "$snapshots" ]]; then
        print_info "Found database snapshots (preserved):"
        echo "$snapshots" | tr '\t' '\n' | sed 's/^/  - /'
    fi
    
    # Check for any remaining S3 buckets with versions
    print_info "Checking for S3 buckets that may need manual cleanup..."
    
    # Note: We don't automatically delete S3 buckets as they may contain important data
    print_warning "Manual cleanup may be required for:"
    print_warning "  - S3 buckets with versioning enabled"
    print_warning "  - CloudWatch log groups (if retention is very long)"
    print_warning "  - ECR repository images"
    print_warning "  - Route 53 records (if managed externally)"
}

# Function to cleanup Terraform state
cleanup_terraform_state() {
    print_info "Cleaning up Terraform state and temporary files..."
    
    cd "$PROJECT_ROOT"
    
    # Remove plan files
    rm -f "destroy-${ENVIRONMENT}.tfplan"
    rm -f "terraform-${ENVIRONMENT}.tfplan"
    
    # Remove lock file if it exists
    rm -f ".terraform.lock.hcl"
    
    print_success "Terraform cleanup completed"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        dev|staging|prod)
            ENVIRONMENT="$1"
            shift
            ;;
        --force)
            FORCE_DESTROY=true
            shift
            ;;
        --no-backup)
            BACKUP_BEFORE_DESTROY=false
            shift
            ;;
        --skip-confirmation)
            SKIP_CONFIRMATION=true
            shift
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
    print_info "Starting infrastructure cleanup"
    print_info "Environment: $ENVIRONMENT"
    print_info "Force destroy: $FORCE_DESTROY"
    print_info "Create backup: $BACKUP_BEFORE_DESTROY"
    
    validate_environment
    check_prerequisites
    check_protected_resources
    backup_terraform_outputs
    create_database_backup
    show_destroy_plan
    get_confirmation
    disable_deletion_protection
    destroy_infrastructure
    cleanup_remaining_resources
    cleanup_terraform_state
    
    print_success "Infrastructure cleanup completed successfully!"
    
    if [[ "$BACKUP_BEFORE_DESTROY" == true ]]; then
        print_info "Database backups are available in AWS RDS snapshots"
    fi
    
    print_info "Remember to:"
    print_info "  1. Check for any manual cleanup needed"
    print_info "  2. Update DNS records if necessary"
    print_info "  3. Clean up any external integrations"
    print_info "  4. Remove any API keys or secrets from external systems"
}

# Execute main function
main "$@"