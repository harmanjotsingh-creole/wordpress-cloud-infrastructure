# CloudWatch Module
# Creates CloudWatch Log Groups, Dashboard, and Alarms

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# CloudWatch Log Group for EC2 System Logs
resource "aws_cloudwatch_log_group" "ec2_system" {
  name              = "/aws/ec2/${var.project_name}-api/system"
  retention_in_days = var.log_retention_days
  skip_destroy      = false

  tags = {
    Name = "${var.project_name}-ec2-system-logs"
    Type = "EC2 System Logs"
  }

  lifecycle {
    prevent_destroy = false
  }
}

# CloudWatch Log Group for Docker Logs
resource "aws_cloudwatch_log_group" "docker" {
  name              = "/aws/ec2/${var.project_name}-api/docker"
  retention_in_days = var.log_retention_days
  skip_destroy      = false

  tags = {
    Name = "${var.project_name}-docker-logs"
    Type = "Docker Logs"
  }

  lifecycle {
    prevent_destroy = false
  }
}

# CloudWatch Log Group for User Data Logs
resource "aws_cloudwatch_log_group" "user_data" {
  name              = "/aws/ec2/${var.project_name}-api/user-data"
  retention_in_days = var.log_retention_days
  skip_destroy      = false

  tags = {
    Name = "${var.project_name}-user-data-logs"
    Type = "User Data Logs"
  }

  lifecycle {
    prevent_destroy = false
  }
}

# CloudWatch Log Group for Backup Logs
resource "aws_cloudwatch_log_group" "backups" {
  name              = "/aws/ec2/${var.project_name}-api/backups"
  retention_in_days = var.log_retention_days
  skip_destroy      = false

  tags = {
    Name = "${var.project_name}-backup-logs"
    Type = "Backup Logs"
  }

  lifecycle {
    prevent_destroy = false
  }
}

# CloudWatch Dashboard
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.project_name}-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/ApplicationELB", "TargetResponseTime", { "stat" = "Average", "label" = "ALB Response Time" }],
            [".", "RequestCount", { "stat" = "Sum", "label" = "Request Count" }],
            [".", "HTTPCode_Target_2XX_Count", { "stat" = "Sum", "label" = "2XX Responses" }],
            [".", "HTTPCode_Target_4XX_Count", { "stat" = "Sum", "label" = "4XX Errors" }],
            [".", "HTTPCode_Target_5XX_Count", { "stat" = "Sum", "label" = "5XX Errors" }]
          ]
          period = 300
          stat   = "Average"
          region = var.aws_region
          title  = "Application Load Balancer Metrics"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/EC2", "CPUUtilization", { "stat" = "Average", "label" = "CPU Utilization" }],
            [".", "NetworkIn", { "stat" = "Sum", "label" = "Network In" }],
            [".", "NetworkOut", { "stat" = "Sum", "label" = "Network Out" }]
          ]
          period = 300
          stat   = "Average"
          region = var.aws_region
          title  = "EC2 Instance Metrics"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/AutoScaling", "GroupDesiredCapacity", { "stat" = "Average", "label" = "Desired Capacity" }],
            [".", "GroupInServiceInstances", { "stat" = "Average", "label" = "In Service Instances" }],
            [".", "GroupTotalInstances", { "stat" = "Average", "label" = "Total Instances" }]
          ]
          period = 300
          stat   = "Average"
          region = var.aws_region
          title  = "Auto Scaling Group Metrics"
        }
      },
      {
        type   = "log"
        x      = 12
        y      = 6
        width  = 12
        height = 6

        properties = {
          query  = "SOURCE '${aws_cloudwatch_log_group.ec2_system.name}' | SOURCE '${aws_cloudwatch_log_group.docker.name}'\n| fields @timestamp, @message\n| sort @timestamp desc\n| limit 100"
          region = var.aws_region
          title  = "Recent Logs"
        }
      }
    ]
  })
}

# CloudWatch Alarm: ALB Target Health Check Failed
resource "aws_cloudwatch_metric_alarm" "alb_health_check_failed" {
  count               = var.enable_alarms ? 1 : 0
  alarm_name          = "${var.project_name}-alb-health-check-failed"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Average"
  threshold           = 0
  alarm_description   = "Alert when ALB target health checks fail"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }

  tags = {
    Name = "${var.project_name}-alb-health-check-failed-alarm"
  }
}

# CloudWatch Alarm: High ALB Response Time
resource "aws_cloudwatch_metric_alarm" "alb_high_response_time" {
  count               = var.enable_alarms ? 1 : 0
  alarm_name          = "${var.project_name}-alb-high-response-time"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = 300
  statistic           = "Average"
  threshold           = 5 # 5 seconds
  alarm_description   = "Alert when ALB response time is high"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }

  tags = {
    Name = "${var.project_name}-alb-high-response-time-alarm"
  }
}

# Outputs
output "ec2_system_log_group_name" {
  description = "EC2 System Log Group Name"
  value       = aws_cloudwatch_log_group.ec2_system.name
}

output "docker_log_group_name" {
  description = "Docker Log Group Name"
  value       = aws_cloudwatch_log_group.docker.name
}

output "user_data_log_group_name" {
  description = "User Data Log Group Name"
  value       = aws_cloudwatch_log_group.user_data.name
}

output "backups_log_group_name" {
  description = "Backups Log Group Name"
  value       = aws_cloudwatch_log_group.backups.name
}

output "dashboard_url" {
  description = "CloudWatch Dashboard URL"
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.main.dashboard_name}"
}
