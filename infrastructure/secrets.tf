# Secrets Management
# Creates Parameter Store parameter for JWT_SECRET

variable "jwt_secret" {
  description = "JWT Secret (will be generated if not provided). If provided, must be at least 32 characters."
  type        = string
  default     = "" # Will generate a random value if not provided
  # Note: Not marked as sensitive to avoid Terraform crashes when comparing to empty string
  # The value is stored in Parameter Store which is already encrypted (SecureString)
}

# Generate random JWT secret if not provided
# Use length() to check if jwt_secret is empty (works with sensitive values too)
resource "random_string" "jwt_secret" {
  count   = length(var.jwt_secret) == 0 ? 1 : 0
  length  = 64
  special = true
  upper   = true
  lower   = true
}

locals {
  # Use length() to check if jwt_secret is provided (avoids sensitive value comparison issues)
  jwt_secret_value = length(var.jwt_secret) > 0 ? var.jwt_secret : random_string.jwt_secret[0].result
  project_name     = "wordpress-demo" # Hardcoded project name (matches module usage)
}

# Parameter Store parameter for JWT_SECRET
resource "aws_ssm_parameter" "jwt_secret" {
  name        = "/${local.project_name}/JWT_SECRET"
  description = "JWT Secret for WordPress Demo API authentication"
  type        = "SecureString"
  value       = local.jwt_secret_value
  overwrite   = true # Allow overwriting if parameter already exists (idempotent)

  tags = {
    Name        = "${local.project_name}-jwt-secret"
    Description = "JWT Secret for API authentication"
  }

  lifecycle {
    ignore_changes = [value] # Prevent overwriting manually set values after first creation
  }
}

# Outputs
output "jwt_secret_parameter_name" {
  description = "Parameter Store parameter name for JWT_SECRET"
  value       = aws_ssm_parameter.jwt_secret.name
  sensitive   = false
}

output "jwt_secret_parameter_arn" {
  description = "Parameter Store parameter ARN for JWT_SECRET"
  value       = aws_ssm_parameter.jwt_secret.arn
}
