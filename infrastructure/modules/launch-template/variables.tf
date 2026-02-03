variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "wordpress-demo"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.small"
}

variable "key_name" {
  description = "EC2 Key Pair name for SSH access (optional)"
  type        = string
  default     = ""
}

variable "ec2_security_group_id" {
  description = "EC2 Security Group ID"
  type        = string
}

variable "iam_instance_profile_name" {
  description = "IAM Instance Profile Name"
  type        = string
}

variable "ansible_bucket" {
  description = "S3 bucket name for Ansible playbooks"
  type        = string
}

variable "docker_image_uri" {
  description = "Docker image URI from ECR"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "efs_file_system_id" {
  description = "EFS File System ID"
  type        = string
}

variable "efs_dns_name" {
  description = "EFS DNS name for mounting (e.g., fs-12345678.efs.us-east-1.amazonaws.com)"
  type        = string
}

variable "jwt_secret_parameter" {
  description = "Parameter Store parameter name for JWT_SECRET"
  type        = string
}
