variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "wordpress-demo"
}

variable "role" {
  description = "ASG role (reader or writer)"
  type        = string
  validation {
    condition     = contains(["reader", "writer"], var.role)
    error_message = "Role must be either 'reader' or 'writer'."
  }
}

variable "min_size" {
  description = "Minimum number of instances"
  type        = number
}

variable "max_size" {
  description = "Maximum number of instances"
  type        = number
}

variable "desired_capacity" {
  description = "Desired number of instances"
  type        = number
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for ASG"
  type        = list(string)
}

variable "target_group_arns" {
  description = "Target Group ARNs to attach to ASG"
  type        = list(string)
}

variable "launch_template_id" {
  description = "Launch Template ID"
  type        = string
}

variable "launch_template_version" {
  description = "Launch Template Version (use '$Latest' for latest)"
  type        = string
  default     = "$Latest"
}
