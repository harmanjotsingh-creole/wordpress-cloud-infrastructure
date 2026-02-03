# EFS Module
# Creates EFS file system for SQLite database storage (shared across EC2 instances)

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# EFS File System
resource "aws_efs_file_system" "main" {
  creation_token   = "${var.project_name}-efs-${formatdate("YYYYMMDDhhmmss", timestamp())}"
  performance_mode = var.performance_mode
  throughput_mode  = var.throughput_mode
  encrypted        = true
  kms_key_id       = null # Uses AWS managed key

  tags = {
    Name        = "${var.project_name}-efs"
    Description = "EFS for SQLite database storage - shared across EC2 instances"
    Performance = var.performance_mode
    Throughput  = var.throughput_mode
  }

  lifecycle {
    ignore_changes = [creation_token]
  }
}

# EFS Mount Targets (one per private subnet for high availability)
# Note: AWS does not support tags on mount targets - tags are only applied to the file system
# Using fixed count of 2 (for 2 AZs) to avoid "count depends on resource attributes" error
resource "aws_efs_mount_target" "main" {
  count           = 2
  file_system_id  = aws_efs_file_system.main.id
  subnet_id       = var.private_subnet_ids[count.index]
  security_groups = [var.efs_security_group_id]
}

# EFS Backup Policy (optional - can be enabled for automated backups)
resource "aws_efs_backup_policy" "main" {
  file_system_id = aws_efs_file_system.main.id

  backup_policy {
    status = var.enable_backup ? "ENABLED" : "DISABLED"
  }
}

# Outputs
output "efs_file_system_id" {
  description = "EFS File System ID"
  value       = aws_efs_file_system.main.id
}

output "efs_file_system_arn" {
  description = "EFS File System ARN"
  value       = aws_efs_file_system.main.arn
}

output "efs_dns_name" {
  description = "EFS DNS name for mounting"
  value       = "${aws_efs_file_system.main.id}.efs.${var.aws_region}.amazonaws.com"
}

output "efs_mount_target_ids" {
  description = "EFS Mount Target IDs"
  value       = aws_efs_mount_target.main[*].id
}
