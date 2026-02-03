variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "wordpress-demo"
}

variable "aws_account_id" {
  description = "AWS Account ID"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "efs_file_system_arn" {
  description = "EFS File System ARN"
  type        = string
}

variable "ansible_bucket_arn" {
  description = "S3 bucket ARN for Ansible playbooks"
  type        = string
}

variable "backups_bucket_arn" {
  description = "S3 bucket ARN for backups"
  type        = string
}
