variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "wordpress-demo"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch Log retention in days"
  type        = number
  default     = 7
}

variable "enable_alarms" {
  description = "Enable CloudWatch alarms"
  type        = bool
  default     = true
}

variable "alb_arn_suffix" {
  description = "ALB ARN suffix (last part of ARN after loadbalancer/)"
  type        = string
  default     = ""
}
