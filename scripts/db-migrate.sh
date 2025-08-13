#!/bin/bash

# Database Migration Script
# This script runs Prisma database migrations for the specified environment

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Default values
ENVIRONMENT="dev"
MIGRATE_COMMAND="deploy"
SKIP_SEED=false

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BACKEND_APP_DIR="$(cd "$PROJECT_ROOT/../jk_tech_backend" && pwd)"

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
Database Migration Script

USAGE:
    $0 [ENVIRONMENT] [OPTIONS]

ENVIRONMENTS:
    dev         Development environment (default)
    staging     Staging environment
    prod        Production environment

OPTIONS:
    -c, --command COMMAND    Migration command: deploy, dev, reset (default: deploy)
    --skip-seed             Skip database seeding
    -h, --help              Show this help message

COMMANDS:
    deploy      Deploy migrations to database (production safe)
    dev         Create and apply new migration in development
    reset       Reset database and apply all migrations (development only)

EXAMPLES:
    $0 dev                              # Deploy migrations to development
    $0 staging --command deploy         # Deploy migrations to staging
    $0 dev --command dev                # Create new migration in development
    $0 dev --command reset              # Reset development database

PREREQUISITES:
    - Terraform infrastructure deployed
    - Docker installed
    - Database accessible

EOF
}

# Function to check prerequisites
check_prerequisites() {
    print_info "Checking prerequisites..."
    
    # Check if Docker is installed
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed. Please install it first."
        exit 1
    fi
    
    # Check if backend application exists
    if [[ ! -f "$BACKEND_APP_DIR/package.json" ]]; then
        print_error "Backend application not found. Expected: $BACKEND_APP_DIR/package.json"
        exit 1
    fi
    
    # Check if Prisma schema exists
    if [[ ! -f "$BACKEND_APP_DIR/prisma/schema.prisma" ]]; then
        print_error "Prisma schema not found. Expected: $BACKEND_APP_DIR/prisma/schema.prisma"
        exit 1
    fi
    
    print_success "All prerequisites are satisfied"
}

# Function to get database connection details
get_database_connection() {
    print_info "Getting database connection details..."
    
    cd "$PROJECT_ROOT"
    
    # Check if Terraform state exists
    if ! terraform show &> /dev/null; then
        print_error "Terraform state not found. Please deploy infrastructure first."
        exit 1
    fi
    
    # Get database connection details from Terraform output
    local db_endpoint=""
    local db_name=""
    local db_username=""
    
    if terraform output -raw database_endpoint &> /dev/null; then
        db_endpoint=$(terraform output -raw database_endpoint)
        db_name=$(terraform output -raw database_name)
        
        # Try to get username from Terraform vars or use default
        db_username=${TF_VAR_db_master_username:-postgres}
        
        print_success "Database connection details obtained"
        print_info "Endpoint: $db_endpoint"
        print_info "Database: $db_name"
        print_info "Username: $db_username"
        
        # Export for use in functions
        export DB_ENDPOINT="$db_endpoint"
        export DB_NAME="$db_name"
        export DB_USERNAME="$db_username"
    else
        print_error "Database not yet created. Please deploy infrastructure first."
        exit 1
    fi
}

# Function to construct database URL
get_database_url() {
    if [[ -z "$TF_VAR_db_master_password" ]]; then
        print_warning "TF_VAR_db_master_password not set. Please provide database password."
        read -s -p "Database password: " db_password
        echo
        export TF_VAR_db_master_password="$db_password"
    fi
    
    echo "postgresql://${DB_USERNAME}:${TF_VAR_db_master_password}@${DB_ENDPOINT}:5432/${DB_NAME}"
}

# Function to run migration using Docker
run_migration() {
    local database_url="$1"
    local command="$2"
    
    print_info "Running database migration: $command"
    
    cd "$BACKEND_APP_DIR"
    
    case "$command" in
        deploy)
            print_info "Deploying database migrations..."
            docker run --rm \
                -e DATABASE_URL="$database_url" \
                -v "$(pwd):/app" \
                -w /app \
                node:18-alpine \
                sh -c "npm ci --only=production && npx prisma migrate deploy"
            ;;
        dev)
            if [[ "$ENVIRONMENT" != "dev" ]]; then
                print_error "Development migrations can only be run in dev environment"
                exit 1
            fi
            print_info "Creating and applying new migration..."
            docker run --rm -it \
                -e DATABASE_URL="$database_url" \
                -v "$(pwd):/app" \
                -w /app \
                node:18-alpine \
                sh -c "npm ci && npx prisma migrate dev"
            ;;
        reset)
            if [[ "$ENVIRONMENT" != "dev" ]]; then
                print_error "Database reset can only be run in dev environment"
                exit 1
            fi
            print_warning "This will DESTROY all data in the database!"
            read -p "Are you sure you want to continue? (y/N): " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                print_info "Resetting database..."
                docker run --rm \
                    -e DATABASE_URL="$database_url" \
                    -v "$(pwd):/app" \
                    -w /app \
                    node:18-alpine \
                    sh -c "npm ci && npx prisma migrate reset --force"
            else
                print_info "Database reset cancelled."
                exit 0
            fi
            ;;
        *)
            print_error "Invalid migration command: $command"
            exit 1
            ;;
    esac
    
    print_success "Migration completed successfully"
}

# Function to run database seeding
run_seeding() {
    if [[ "$SKIP_SEED" == true ]]; then
        print_info "Skipping database seeding (--skip-seed flag set)"
        return 0
    fi
    
    local database_url="$1"
    
    print_info "Running database seeding..."
    
    cd "$BACKEND_APP_DIR"
    
    # Check if seed script exists
    if [[ ! -f "prisma/seed.ts" ]]; then
        print_warning "No seed script found. Skipping seeding."
        return 0
    fi
    
    docker run --rm \
        -e DATABASE_URL="$database_url" \
        -v "$(pwd):/app" \
        -w /app \
        node:18-alpine \
        sh -c "npm ci && npx prisma db seed"
    
    print_success "Database seeding completed"
}

# Function to verify migration
verify_migration() {
    local database_url="$1"
    
    print_info "Verifying database migration..."
    
    cd "$BACKEND_APP_DIR"
    
    # Check migration status
    docker run --rm \
        -e DATABASE_URL="$database_url" \
        -v "$(pwd):/app" \
        -w /app \
        node:18-alpine \
        sh -c "npm ci --only=production && npx prisma migrate status"
    
    # Validate database schema
    docker run --rm \
        -e DATABASE_URL="$database_url" \
        -v "$(pwd):/app" \
        -w /app \
        node:18-alpine \
        sh -c "npx prisma validate"
    
    print_success "Database migration verified"
}

# Function to create database backup (production)
create_backup() {
    if [[ "$ENVIRONMENT" == "prod" && "$MIGRATE_COMMAND" != "deploy" ]]; then
        print_info "Creating database backup before migration..."
        
        cd "$PROJECT_ROOT"
        
        local db_instance_id=$(terraform output -raw db_instance_id)
        local backup_identifier="${db_instance_id}-backup-$(date +%Y%m%d%H%M%S)"
        
        aws rds create-db-snapshot \
            --db-instance-identifier "$db_instance_id" \
            --db-snapshot-identifier "$backup_identifier" \
            --region "${AWS_DEFAULT_REGION:-us-west-2}"
        
        print_success "Database backup created: $backup_identifier"
    fi
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        dev|staging|prod)
            ENVIRONMENT="$1"
            shift
            ;;
        -c|--command)
            MIGRATE_COMMAND="$2"
            shift 2
            ;;
        --skip-seed)
            SKIP_SEED=true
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

# Validate migration command
case "$MIGRATE_COMMAND" in
    deploy|dev|reset)
        ;;
    *)
        print_error "Invalid migration command: $MIGRATE_COMMAND"
        show_help
        exit 1
        ;;
esac

# Main execution
main() {
    print_info "Starting database migration"
    print_info "Environment: $ENVIRONMENT"
    print_info "Command: $MIGRATE_COMMAND"
    
    check_prerequisites
    get_database_connection
    
    local database_url=$(get_database_url)
    
    create_backup
    run_migration "$database_url" "$MIGRATE_COMMAND"
    
    # Only run seeding for deploy and reset commands
    if [[ "$MIGRATE_COMMAND" == "deploy" || "$MIGRATE_COMMAND" == "reset" ]]; then
        run_seeding "$database_url"
    fi
    
    verify_migration "$database_url"
    
    print_success "Database migration completed successfully!"
    
    # Show connection info for verification
    print_info "Database is ready for connections"
    print_info "Connection string: postgresql://${DB_USERNAME}:****@${DB_ENDPOINT}:5432/${DB_NAME}"
}

# Execute main function
main "$@"