# Terraform version constraints and provider requirements
# This file defines the minimum versions and provider configurations

terraform {
  required_version = ">= 1.5.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    
    random = {
      source  = "hashicorp/random"
      version = "~> 3.1"
    }
    
    null = {
      source  = "hashicorp/null"
      version = "~> 3.1"
    }
    
    local = {
      source  = "hashicorp/local"
      version = "~> 2.1"
    }
    
    template = {
      source  = "hashicorp/template"
      version = "~> 2.2"
    }
  }
  
  # Terraform state backend configuration
  # Configure this via terraform init with backend config file
  # Example: terraform init -backend-config=backend.conf
  #
  # backend.conf should contain:
  # bucket         = "your-terraform-state-bucket"
  # key            = "user-doc-api/terraform.tfstate"
  # region         = "us-west-2"
  # encrypt        = true
  # dynamodb_table = "terraform-state-lock"
  # versioning     = true
}

# AWS Provider Configuration
provider "aws" {
  region = var.aws_region
  
  # Default tags for all resources
  default_tags {
    tags = {
      Project           = var.project_name
      Environment       = var.environment
      ManagedBy        = "Terraform"
      Owner            = var.owner
      TerraformVersion = "1.5+"
      CreatedDate      = formatdate("YYYY-MM-DD", timestamp())
    }
  }
  
  # Skip metadata API check for faster startup
  skip_metadata_api_check = false
  
  # Skip region validation for custom regions
  skip_region_validation = false
  
  # Skip credentials validation for faster startup
  skip_credentials_validation = false
  
  # Maximum retries for AWS API calls
  max_retries = 3
}

# Random provider for generating passwords and secrets
provider "random" {
  # No configuration needed
}

# Null provider for conditional resources
provider "null" {
  # No configuration needed
}

# Local provider for local operations
provider "local" {
  # No configuration needed
}

# Template provider for file templating
provider "template" {
  # No configuration needed
}

# Terraform configuration for state locking and consistency
# This ensures that only one person can run Terraform at a time
# and prevents corruption of the state file

# Note: Before running terraform init, create the S3 bucket and DynamoDB table:
#
# 1. Create S3 bucket for state storage:
#    aws s3 mb s3://your-terraform-state-bucket-name --region us-west-2
#    aws s3api put-bucket-versioning --bucket your-terraform-state-bucket-name --versioning-configuration Status=Enabled
#    aws s3api put-bucket-encryption --bucket your-terraform-state-bucket-name --server-side-encryption-configuration '{
#      "Rules": [
#        {
#          "ApplyServerSideEncryptionByDefault": {
#            "SSEAlgorithm": "AES256"
#          }
#        }
#      ]
#    }'
#
# 2. Create DynamoDB table for state locking:
#    aws dynamodb create-table \
#      --table-name terraform-state-lock \
#      --attribute-definitions AttributeName=LockID,AttributeType=S \
#      --key-schema AttributeName=LockID,KeyType=HASH \
#      --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5 \
#      --region us-west-2
#
# 3. Create backend configuration file (backend.conf):
#    bucket         = "your-terraform-state-bucket-name"
#    key            = "user-doc-api/terraform.tfstate"
#    region         = "us-west-2"
#    encrypt        = true
#    dynamodb_table = "terraform-state-lock"
#
# 4. Initialize Terraform with backend configuration:
#    terraform init -backend-config=backend.conf
#
# Alternative: You can also specify backend configuration directly in main.tf:
#
# terraform {
#   backend "s3" {
#     bucket         = "your-terraform-state-bucket"
#     key            = "user-doc-api/terraform.tfstate"
#     region         = "us-west-2"
#     encrypt        = true
#     dynamodb_table = "terraform-state-lock"
#   }
# }