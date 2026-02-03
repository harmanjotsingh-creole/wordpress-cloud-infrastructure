# Terraform Import Configuration
# This file uses data sources to detect existing resources
# for idempotent, IaC-based resource management

# Get current AWS account ID
data "aws_caller_identity" "current" {}

# Use local project name from secrets.tf
locals {
  # Reference to project_name from secrets.tf if not already defined
  import_project_name = try(local.project_name, "wordpress-demo")
}

# Data sources to find existing resources
# These will be used for conditional import/creation

# Note: AWS EIPs don't have a bulk data source, so we handle this in VPC module directly

# Resource detection is now handled directly in each module
# This provides better encapsulation and idempotency

# The VPC module detects and reuses existing NAT Gateway EIPs
# Other modules use lifecycle rules (prevent_destroy, overwrite, etc.) for idempotency
