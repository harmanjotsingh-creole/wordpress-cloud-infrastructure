variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "wordpress-demo"
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for EFS mount targets"
  type        = list(string)
}

variable "efs_security_group_id" {
  description = "Security Group ID for EFS"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "performance_mode" {
  description = "EFS performance mode (generalPurpose or maxIO)"
  type        = string
  default     = "generalPurpose"
}

variable "throughput_mode" {
  description = "EFS throughput mode (bursting or provisioned)"
  type        = string
  default     = "bursting"
}

variable "enable_backup" {
  description = "Enable automated EFS backups"
  type        = bool
  default     = false
}
