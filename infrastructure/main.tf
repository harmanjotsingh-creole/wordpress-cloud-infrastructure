terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Backend configuration - S3 bucket details provided via -backend-config flags
  # This allows dynamic bucket creation based on AWS Account ID
  backend "s3" {
    # bucket, key, and region provided via -backend-config
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "wordpress-demo-continuous-delivery"
      ManagedBy   = "terraform"
      Environment = "production"
    }
  }
}

# Data sources
# data "aws_caller_identity" "current" {} # Moved to imports.tf
data "aws_availability_zones" "available" {
  state = "available"
}

# Variables
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "docker_image_uri" {
  description = "Docker image URI for the application"
  type        = string
}

variable "docker_image_tag" {
  description = "Docker image tag"
  type        = string
}

variable "ansible_s3_bucket" {
  description = "S3 bucket name for Ansible playbooks (created by GitHub Actions)"
  type        = string
}

variable "backups_s3_bucket" {
  description = "S3 bucket name for backups (created by GitHub Actions/Bootstrap)"
  type        = string
}

# S3 Bucket for Ansible Playbooks (created by GitHub Actions, referenced here)
data "aws_s3_bucket" "ansible" {
  bucket = var.ansible_s3_bucket
}

# S3 Bucket for Terraform State (created by bootstrap script)
# This is referenced but not managed by this Terraform code

# S3 Bucket for Backups (Managed via Bootstrap for Persistence)
data "aws_s3_bucket" "backups" {
  bucket = var.backups_s3_bucket
}

# Outputs
output "ansible_s3_bucket" {
  description = "S3 bucket for Ansible playbooks"
  value       = var.ansible_s3_bucket
}

output "backups_s3_bucket" {
  description = "S3 bucket for backups"
  value       = data.aws_s3_bucket.backups.id
}

output "aws_account_id" {
  description = "AWS Account ID"
  value       = data.aws_caller_identity.current.account_id
}

output "aws_region" {
  description = "AWS Region"
  value       = var.aws_region
}

# ============================================================================
# Infrastructure Modules
# ============================================================================

# Module: VPC & Networking
module "vpc" {
  source = "./modules/vpc"

  project_name         = "wordpress-demo"
  vpc_cidr             = "10.0.0.0/16"
  public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnet_cidrs = ["10.0.10.0/24", "10.0.11.0/24"]
  availability_zones   = slice(data.aws_availability_zones.available.names, 0, 2)
}

# Module: Security Groups
module "security_groups" {
  source = "./modules/security-groups"

  project_name = "wordpress-demo"
  vpc_id       = module.vpc.vpc_id
  vpc_cidr     = module.vpc.vpc_cidr
}

# Module: VPC Endpoints (for SSM Session Manager)
module "vpc_endpoints" {
  source = "./modules/vpc-endpoints"

  project_name       = "wordpress-demo"
  vpc_id             = module.vpc.vpc_id
  vpc_cidr           = module.vpc.vpc_cidr
  private_subnet_ids = module.vpc.private_subnet_ids
  aws_region         = var.aws_region
}


# Module: EFS
module "efs" {
  source = "./modules/efs"

  project_name          = "wordpress-demo"
  private_subnet_ids    = module.vpc.private_subnet_ids
  efs_security_group_id = module.security_groups.efs_security_group_id
  aws_region            = var.aws_region
  performance_mode      = "generalPurpose" # Accepted decision from CRITICAL_BLOCKERS
  throughput_mode       = "bursting"       # Accepted decision from CRITICAL_BLOCKERS
  enable_backup         = false
}

# Module: IAM Roles
module "iam" {
  source = "./modules/iam"

  project_name        = "wordpress-demo"
  aws_account_id      = data.aws_caller_identity.current.account_id
  aws_region          = var.aws_region
  efs_file_system_arn = module.efs.efs_file_system_arn
  ansible_bucket_arn  = data.aws_s3_bucket.ansible.arn
  backups_bucket_arn  = data.aws_s3_bucket.backups.arn
}

# Module: Launch Templates
module "launch_template" {
  source = "./modules/launch-template"

  project_name              = "wordpress-demo"
  instance_type             = "t3.small" # Accepted decision from CRITICAL_BLOCKERS
  ec2_security_group_id     = module.security_groups.ec2_security_group_id
  iam_instance_profile_name = module.iam.ec2_instance_profile_name
  ansible_bucket            = var.ansible_s3_bucket
  docker_image_uri          = var.docker_image_uri
  aws_region                = var.aws_region
  efs_file_system_id        = module.efs.efs_file_system_id
  efs_dns_name              = module.efs.efs_dns_name
  jwt_secret_parameter      = aws_ssm_parameter.jwt_secret.name
}

# Module: ALB
module "alb" {
  source = "./modules/alb"

  project_name          = "wordpress-demo"
  vpc_id                = module.vpc.vpc_id
  public_subnet_ids     = module.vpc.public_subnet_ids
  alb_security_group_id = module.security_groups.alb_security_group_id
}

# Module: ASG - Reader (2-5 instances for GET requests)
module "asg_reader" {
  source = "./modules/asg"

  project_name            = "wordpress-demo"
  role                    = "reader"
  min_size                = 2
  max_size                = 5
  desired_capacity        = 2
  private_subnet_ids      = module.vpc.private_subnet_ids
  target_group_arns       = [module.alb.reader_target_group_arn]
  launch_template_id      = module.launch_template.reader_launch_template_id
  launch_template_version = module.launch_template.reader_launch_template_latest_version
}

# Module: ASG - Writer (1 instance for POST/PUT/DELETE requests)
module "asg_writer" {
  source = "./modules/asg"

  project_name            = "wordpress-demo"
  role                    = "writer"
  min_size                = 1
  max_size                = 1
  desired_capacity        = 1
  private_subnet_ids      = module.vpc.private_subnet_ids
  target_group_arns       = [module.alb.writer_target_group_arn]
  launch_template_id      = module.launch_template.writer_launch_template_id
  launch_template_version = module.launch_template.writer_launch_template_latest_version
}

# Module: CloudWatch
module "cloudwatch" {
  source = "./modules/cloudwatch"

  project_name       = "wordpress-demo"
  aws_region         = var.aws_region
  log_retention_days = 7
  enable_alarms      = true
  alb_arn_suffix     = module.alb.alb_arn_suffix # ALB ARN suffix for CloudWatch alarms (format: app/name/id)
}

# ============================================================================
# Additional Outputs
# ============================================================================

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "alb_dns_name" {
  description = "Application Load Balancer DNS name"
  value       = module.alb.alb_dns_name
}

output "alb_url" {
  description = "Application Load Balancer URL"
  value       = "http://${module.alb.alb_dns_name}"
}

output "efs_file_system_id" {
  description = "EFS File System ID"
  value       = module.efs.efs_file_system_id
}

output "efs_id" {
  description = "EFS ID (short form for scripts)"
  value       = module.efs.efs_file_system_id
}

output "reader_asg_name" {
  description = "Reader Auto Scaling Group Name"
  value       = module.asg_reader.asg_name
}

output "writer_asg_name" {
  description = "Writer Auto Scaling Group Name"
  value       = module.asg_writer.asg_name
}

output "cloudwatch_dashboard_url" {
  description = "CloudWatch Dashboard URL"
  value       = module.cloudwatch.dashboard_url
}

output "ssm_session_manager_info" {
  description = "SSM Session Manager connection info"
  value = {
    enabled = true
    command = "aws ssm start-session --target <instance-id> --region ${var.aws_region}"
    note    = "Use 'aws ec2 describe-instances' to get instance IDs, then connect via Session Manager without SSH"
  }
}
