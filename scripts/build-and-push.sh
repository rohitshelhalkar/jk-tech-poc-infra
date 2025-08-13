#!/bin/bash

# Build and Push Docker Image Script
# This script builds the Docker image and pushes it to ECR

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Default values
ENVIRONMENT="dev"
IMAGE_TAG="latest"
BUILD_ARGS=""
DOCKERFILE="Dockerfile"
BUILD_CONTEXT="."
SKIP_TESTS=false
FORCE_BUILD=false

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
Build and Push Docker Image Script

USAGE:
    $0 [ENVIRONMENT] [OPTIONS]

ENVIRONMENTS:
    dev         Development environment (default)
    staging     Staging environment
    prod        Production environment

OPTIONS:
    -t, --tag TAG            Image tag (default: latest)
    --build-arg ARG=VALUE    Build argument to pass to Docker
    -f, --dockerfile FILE    Dockerfile path (default: Dockerfile)
    -c, --context PATH       Build context path (default: .)
    --skip-tests            Skip running tests before build
    --force                 Force rebuild even if image exists
    -h, --help              Show this help message

EXAMPLES:
    $0 dev                                    # Build and push dev image
    $0 prod --tag v1.2.3                     # Build and push prod image with tag v1.2.3
    $0 staging --build-arg NODE_ENV=staging   # Build with custom build arg
    $0 dev --skip-tests --force               # Force rebuild without tests

PREREQUISITES:
    - AWS CLI configured with appropriate credentials
    - Docker installed and running
    - ECR repository already created (via Terraform)

EOF
}

# Function to check prerequisites
check_prerequisites() {
    print_info "Checking prerequisites..."
    
    # Check if Docker is installed and running
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed. Please install it first."
        exit 1
    fi
    
    if ! docker info &> /dev/null; then
        print_error "Docker daemon is not running. Please start Docker."
        exit 1
    fi
    
    # Check if AWS CLI is installed and configured
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed. Please install it first."
        exit 1
    fi
    
    if ! aws sts get-caller-identity &> /dev/null; then
        print_error "AWS credentials are not configured properly."
        exit 1
    fi
    
    # Check if we're in the right directory
    if [[ ! -f "$BACKEND_APP_DIR/package.json" ]]; then
        print_error "Backend application not found. Expected: $BACKEND_APP_DIR/package.json"
        exit 1
    fi
    
    print_success "All prerequisites are satisfied"
}

# Function to get ECR repository URL
get_ecr_repository_url() {
    print_info "Getting ECR repository URL..."
    
    cd "$PROJECT_ROOT"
    
    # Try to get ECR URL from Terraform output
    local ecr_url=""
    if terraform output -raw ecr_repository_url &> /dev/null; then
        ecr_url=$(terraform output -raw ecr_repository_url)
        print_success "ECR repository URL: $ecr_url"
        echo "$ecr_url"
        return 0
    fi
    
    # If Terraform output not available, try to construct URL
    local aws_account_id=$(aws sts get-caller-identity --query Account --output text)
    local aws_region=${AWS_DEFAULT_REGION:-us-west-2}
    local repository_name="user-doc-api-${ENVIRONMENT}-app"
    
    ecr_url="${aws_account_id}.dkr.ecr.${aws_region}.amazonaws.com/${repository_name}"
    
    # Check if repository exists
    if aws ecr describe-repositories --repository-names "$repository_name" --region "$aws_region" &> /dev/null; then
        print_success "ECR repository found: $ecr_url"
        echo "$ecr_url"
        return 0
    else
        print_error "ECR repository not found. Please deploy infrastructure first using: ./scripts/deploy.sh $ENVIRONMENT --action apply"
        exit 1
    fi
}

# Function to run tests
run_tests() {
    if [[ "$SKIP_TESTS" == true ]]; then
        print_info "Skipping tests (--skip-tests flag set)"
        return 0
    fi
    
    print_info "Running tests..."
    
    cd "$BACKEND_APP_DIR"
    
    # Check if node_modules exists
    if [[ ! -d "node_modules" ]]; then
        print_info "Installing dependencies..."
        npm ci
    fi
    
    # Run linting
    print_info "Running ESLint..."
    npm run lint || {
        print_error "Linting failed. Fix linting errors before building."
        exit 1
    }
    
    # Run tests
    print_info "Running unit tests..."
    npm run test || {
        print_error "Tests failed. Fix test failures before building."
        exit 1
    }
    
    # Run type checking
    if npm run --silent type-check &> /dev/null; then
        print_info "Running type checking..."
        npm run type-check || {
            print_error "Type checking failed. Fix type errors before building."
            exit 1
        }
    fi
    
    print_success "All tests passed"
}

# Function to get image metadata
get_image_metadata() {
    local git_commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
    local git_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
    local build_date=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    local version=$(grep '"version"' package.json | sed 's/.*"version": *"\([^"]*\)".*/\1/')
    
    echo "GIT_COMMIT=$git_commit"
    echo "GIT_BRANCH=$git_branch"
    echo "BUILD_DATE=$build_date"
    echo "VERSION=$version"
    echo "ENVIRONMENT=$ENVIRONMENT"
}

# Function to build Docker image
build_image() {
    print_info "Building Docker image..."
    
    cd "$BACKEND_APP_DIR"
    
    local ecr_url="$1"
    local full_image_tag="${ecr_url}:${IMAGE_TAG}"
    local git_commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
    local git_tag="${ecr_url}:${git_commit}"
    
    # Check if image already exists (unless force build)
    if [[ "$FORCE_BUILD" == false ]]; then
        if docker manifest inspect "$full_image_tag" &> /dev/null; then
            print_warning "Image $full_image_tag already exists. Use --force to rebuild."
            return 0
        fi
    fi
    
    # Prepare build arguments
    local docker_build_args=()
    
    # Add custom build args
    if [[ -n "$BUILD_ARGS" ]]; then
        for arg in $BUILD_ARGS; do
            docker_build_args+=(--build-arg "$arg")
        done
    fi
    
    # Add metadata build args
    local metadata=$(get_image_metadata)
    while IFS= read -r line; do
        if [[ -n "$line" ]]; then
            docker_build_args+=(--build-arg "$line")
        fi
    done <<< "$metadata"
    
    # Add environment-specific build args
    docker_build_args+=(--build-arg "NODE_ENV=production")
    docker_build_args+=(--build-arg "ENVIRONMENT=$ENVIRONMENT")
    
    # Build image with multiple tags
    print_info "Building image: $full_image_tag"
    docker build \
        "${docker_build_args[@]}" \
        -f "$DOCKERFILE" \
        -t "$full_image_tag" \
        -t "$git_tag" \
        "$BUILD_CONTEXT"
    
    # Verify image was built
    if docker images "$ecr_url" | grep -q "$IMAGE_TAG"; then
        print_success "Docker image built successfully"
        
        # Show image size
        local image_size=$(docker images --format "table {{.Size}}" "$full_image_tag" | tail -n 1)
        print_info "Image size: $image_size"
    else
        print_error "Failed to build Docker image"
        exit 1
    fi
}

# Function to push image to ECR
push_image() {
    print_info "Pushing image to ECR..."
    
    local ecr_url="$1"
    local aws_region=${AWS_DEFAULT_REGION:-us-west-2}
    local full_image_tag="${ecr_url}:${IMAGE_TAG}"
    local git_commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
    local git_tag="${ecr_url}:${git_commit}"
    
    # Login to ECR
    print_info "Logging in to ECR..."
    aws ecr get-login-password --region "$aws_region" | \
        docker login --username AWS --password-stdin "$ecr_url"
    
    # Push images
    print_info "Pushing image: $full_image_tag"
    docker push "$full_image_tag"
    
    print_info "Pushing image: $git_tag"
    docker push "$git_tag"
    
    # Tag and push as 'latest' for main/master branch
    local git_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
    if [[ "$git_branch" == "main" || "$git_branch" == "master" ]] && [[ "$IMAGE_TAG" != "latest" ]]; then
        local latest_tag="${ecr_url}:latest"
        print_info "Tagging and pushing as latest: $latest_tag"
        docker tag "$full_image_tag" "$latest_tag"
        docker push "$latest_tag"
    fi
    
    print_success "Images pushed successfully to ECR"
    
    # Show pushed images
    print_info "Pushed images:"
    echo "  - $full_image_tag"
    echo "  - $git_tag"
    if [[ "$git_branch" == "main" || "$git_branch" == "master" ]] && [[ "$IMAGE_TAG" != "latest" ]]; then
        echo "  - ${ecr_url}:latest"
    fi
}

# Function to cleanup local images
cleanup_images() {
    print_info "Cleaning up local images..."
    
    local ecr_url="$1"
    
    # Remove locally built images to save space
    docker images --format "table {{.Repository}}:{{.Tag}}" | \
        grep "$ecr_url" | \
        head -n -2 | \
        xargs -r docker rmi || true
    
    # Clean up dangling images
    docker image prune -f || true
    
    print_success "Local images cleaned up"
}

# Function to update ECS service (optional)
update_ecs_service() {
    print_info "Checking if ECS service should be updated..."
    
    cd "$PROJECT_ROOT"
    
    # Get ECS service details from Terraform output
    local cluster_name=""
    local service_name=""
    
    if terraform output -raw ecs_cluster_name &> /dev/null; then
        cluster_name=$(terraform output -raw ecs_cluster_name)
        service_name=$(terraform output -raw ecs_service_name)
        
        if [[ -n "$cluster_name" && -n "$service_name" ]]; then
            print_info "Updating ECS service: $service_name in cluster: $cluster_name"
            
            aws ecs update-service \
                --cluster "$cluster_name" \
                --service "$service_name" \
                --force-new-deployment \
                --region "${AWS_DEFAULT_REGION:-us-west-2}"
            
            print_success "ECS service update initiated"
            print_info "Service will use the new image on next task replacement"
        else
            print_warning "ECS service details not found. Service update skipped."
        fi
    else
        print_warning "Terraform outputs not available. ECS service update skipped."
    fi
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        dev|staging|prod)
            ENVIRONMENT="$1"
            shift
            ;;
        -t|--tag)
            IMAGE_TAG="$2"
            shift 2
            ;;
        --build-arg)
            BUILD_ARGS="$BUILD_ARGS $2"
            shift 2
            ;;
        -f|--dockerfile)
            DOCKERFILE="$2"
            shift 2
            ;;
        -c|--context)
            BUILD_CONTEXT="$2"
            shift 2
            ;;
        --skip-tests)
            SKIP_TESTS=true
            shift
            ;;
        --force)
            FORCE_BUILD=true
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
    print_info "Starting Docker image build and push"
    print_info "Environment: $ENVIRONMENT"
    print_info "Image tag: $IMAGE_TAG"
    
    check_prerequisites
    
    local ecr_url=$(get_ecr_repository_url)
    
    run_tests
    build_image "$ecr_url"
    push_image "$ecr_url"
    cleanup_images "$ecr_url"
    update_ecs_service
    
    print_success "Build and push completed successfully!"
    print_info "Image URI: ${ecr_url}:${IMAGE_TAG}"
}

# Execute main function
main "$@"