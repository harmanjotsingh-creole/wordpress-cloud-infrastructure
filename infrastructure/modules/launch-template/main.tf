# Launch Template Module
# Creates Launch Templates for Reader and Writer ASGs

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Get latest Amazon Linux 2023 AMI
# Using AL2023 for native EFS support, faster boot times, and built-in AWS tools
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# User Data template
locals {
  user_data = templatefile("${path.module}/user-data.sh", {
    ansible_bucket       = var.ansible_bucket
    docker_image_uri     = var.docker_image_uri
    aws_region           = var.aws_region
    efs_file_system_id   = var.efs_file_system_id
    efs_dns_name         = var.efs_dns_name
    jwt_secret_parameter = var.jwt_secret_parameter
  })
}

# Reader Launch Template (for GET requests)
resource "aws_launch_template" "reader" {
  name_prefix   = "${var.project_name}-reader-"
  image_id      = data.aws_ami.amazon_linux_2023.id
  instance_type = var.instance_type
  key_name      = var.key_name # Optional: for SSH access

  vpc_security_group_ids = [var.ec2_security_group_id]

  iam_instance_profile {
    name = var.iam_instance_profile_name
  }

  user_data = base64encode(local.user_data)

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      delete_on_termination = true
      encrypted             = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name      = "${var.project_name}-reader-instance"
      Role      = "reader"
      ManagedBy = "terraform"
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags = {
      Name      = "${var.project_name}-reader-volume"
      ManagedBy = "terraform"
    }
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name      = "${var.project_name}-reader-launch-template"
    Role      = "reader"
    ManagedBy = "terraform"
  }
}

# Writer Launch Template (for POST/PUT/DELETE requests)
resource "aws_launch_template" "writer" {
  name_prefix   = "${var.project_name}-writer-"
  image_id      = data.aws_ami.amazon_linux_2023.id
  instance_type = var.instance_type
  key_name      = var.key_name # Optional: for SSH access

  vpc_security_group_ids = [var.ec2_security_group_id]

  iam_instance_profile {
    name = var.iam_instance_profile_name
  }

  user_data = base64encode(local.user_data)

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      delete_on_termination = true
      encrypted             = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name      = "${var.project_name}-writer-instance"
      Role      = "writer"
      ManagedBy = "terraform"
    }
  }

  tag_specifications {
    resource_type = "volume"
    tags = {
      Name      = "${var.project_name}-writer-volume"
      ManagedBy = "terraform"
    }
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Name      = "${var.project_name}-writer-launch-template"
    Role      = "writer"
    ManagedBy = "terraform"
  }
}

# Outputs
output "reader_launch_template_id" {
  description = "Reader Launch Template ID"
  value       = aws_launch_template.reader.id
}

output "reader_launch_template_latest_version" {
  description = "Reader Launch Template Latest Version"
  value       = aws_launch_template.reader.latest_version
}

output "writer_launch_template_id" {
  description = "Writer Launch Template ID"
  value       = aws_launch_template.writer.id
}

output "writer_launch_template_latest_version" {
  description = "Writer Launch Template Latest Version"
  value       = aws_launch_template.writer.latest_version
}
