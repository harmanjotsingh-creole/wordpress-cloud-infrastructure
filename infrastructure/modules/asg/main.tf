# Auto Scaling Group Module
# Creates ASG for Reader or Writer role

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Auto Scaling Group
resource "aws_autoscaling_group" "main" {
  name                      = "${var.project_name}-${var.role}-asg"
  vpc_zone_identifier       = var.private_subnet_ids
  target_group_arns         = var.target_group_arns
  health_check_type         = "ELB"
  health_check_grace_period = 300

  min_size         = var.min_size
  max_size         = var.max_size
  desired_capacity = var.desired_capacity

  launch_template {
    id      = var.launch_template_id
    version = var.launch_template_version
  }

  # Instance refresh configuration for rolling updates
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = var.role == "writer" ? 100 : 50 # Writer: 100% (single instance), Reader: 50%
      instance_warmup        = 300
    }
  }

  # Note: Scaling policies are defined as separate resources below (for CloudWatch alarms)

  tag {
    key                 = "Name"
    value               = "${var.project_name}-${var.role}-instance"
    propagate_at_launch = true
  }

  tag {
    key                 = "Role"
    value               = var.role
    propagate_at_launch = true
  }

  tag {
    key                 = "ManagedBy"
    value               = "terraform"
    propagate_at_launch = true
  }

  lifecycle {
    create_before_destroy = true
    ignore_changes = [
      desired_capacity, # Allow manual scaling
      load_balancers,   # Managed by target_group_arns
    ]
  }

  depends_on = [var.launch_template_id]
}

# Auto Scaling Policy: Scale Up (Reader only)
resource "aws_autoscaling_policy" "scale_up" {
  count                  = var.role == "reader" ? 1 : 0
  name                   = "${var.project_name}-${var.role}-scale-up"
  scaling_adjustment     = 1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.main.name
}

# Auto Scaling Policy: Scale Down (Reader only)
resource "aws_autoscaling_policy" "scale_down" {
  count                  = var.role == "reader" ? 1 : 0
  name                   = "${var.project_name}-${var.role}-scale-down"
  scaling_adjustment     = -1
  adjustment_type        = "ChangeInCapacity"
  cooldown               = 300
  autoscaling_group_name = aws_autoscaling_group.main.name
}

# CloudWatch Alarm: High CPU (scale up for Reader only)
resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  count               = var.role == "reader" ? 1 : 0
  alarm_name          = "${var.project_name}-${var.role}-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 70
  alarm_description   = "Scale up when CPU is high"
  alarm_actions       = [aws_autoscaling_policy.scale_up[0].arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.main.name
  }

  tags = {
    Name = "${var.project_name}-${var.role}-cpu-high-alarm"
    Role = var.role
  }
}

# CloudWatch Alarm: Low CPU (scale down for Reader only)
resource "aws_cloudwatch_metric_alarm" "cpu_low" {
  count               = var.role == "reader" ? 1 : 0
  alarm_name          = "${var.project_name}-${var.role}-cpu-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 30
  alarm_description   = "Scale down when CPU is low"
  alarm_actions       = [aws_autoscaling_policy.scale_down[0].arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.main.name
  }

  tags = {
    Name = "${var.project_name}-${var.role}-cpu-low-alarm"
    Role = var.role
  }
}

# Outputs
output "asg_name" {
  description = "Auto Scaling Group Name"
  value       = aws_autoscaling_group.main.name
}

output "asg_arn" {
  description = "Auto Scaling Group ARN"
  value       = aws_autoscaling_group.main.arn
}
