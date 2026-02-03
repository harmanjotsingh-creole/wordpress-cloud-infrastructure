# ALB Module
# Creates Application Load Balancer with method-based routing for read/write split

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = "${var.project_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.alb_security_group_id]
  subnets            = var.public_subnet_ids

  enable_deletion_protection       = false
  enable_http2                     = true
  enable_cross_zone_load_balancing = true

  idle_timeout = 60

  tags = {
    Name = "${var.project_name}-alb"
    Type = "Application Load Balancer"
  }

  lifecycle {
    prevent_destroy = false
    create_before_destroy = false
  }
}

# Target Group for Reader ASG (GET requests)
resource "aws_lb_target_group" "reader" {
  name     = "${var.project_name}-reader-tg"
  port     = 3000
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 10
    interval            = 30
    path                = "/api/tags"
    protocol            = "HTTP"
    matcher             = "200"
    port                = "traffic-port"
  }

  deregistration_delay = 30

  tags = {
    Name = "${var.project_name}-reader-tg"
    Role = "reader"
  }
}

# Target Group for Writer ASG (POST/PUT/DELETE requests)
resource "aws_lb_target_group" "writer" {
  name     = "${var.project_name}-writer-tg"
  port     = 3000
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 10
    interval            = 30
    path                = "/api/tags"
    protocol            = "HTTP"
    matcher             = "200"
    port                = "traffic-port"
  }

  deregistration_delay = 60 # Longer delay for writer (handles active requests)

  tags = {
    Name = "${var.project_name}-writer-tg"
    Role = "writer"
  }
}

# Default Listener (HTTP - redirects to HTTPS if certificate is configured)
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.reader.arn # Default to reader (most traffic is GET)
  }
}

# Listener Rule: Route GET requests to Reader ASG
resource "aws_lb_listener_rule" "reader_get" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 100

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.reader.arn
  }

  condition {
    http_request_method {
      values = ["GET"]
    }
  }

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  tags = {
    Name = "${var.project_name}-reader-get-rule"
    Role = "reader"
  }
}

# Listener Rule: Route POST requests to Writer ASG
resource "aws_lb_listener_rule" "writer_post" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 200

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.writer.arn
  }

  condition {
    http_request_method {
      values = ["POST"]
    }
  }

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  tags = {
    Name = "${var.project_name}-writer-post-rule"
    Role = "writer"
  }
}

# Listener Rule: Route PUT requests to Writer ASG
resource "aws_lb_listener_rule" "writer_put" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 300

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.writer.arn
  }

  condition {
    http_request_method {
      values = ["PUT"]
    }
  }

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  tags = {
    Name = "${var.project_name}-writer-put-rule"
    Role = "writer"
  }
}

# Listener Rule: Route DELETE requests to Writer ASG
resource "aws_lb_listener_rule" "writer_delete" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 400

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.writer.arn
  }

  condition {
    http_request_method {
      values = ["DELETE"]
    }
  }

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }

  tags = {
    Name = "${var.project_name}-writer-delete-rule"
    Role = "writer"
  }
}

# Outputs
output "alb_arn" {
  description = "Application Load Balancer ARN"
  value       = aws_lb.main.arn
}

output "alb_dns_name" {
  description = "Application Load Balancer DNS name"
  value       = aws_lb.main.dns_name
}

output "alb_zone_id" {
  description = "Application Load Balancer Zone ID"
  value       = aws_lb.main.zone_id
}

output "reader_target_group_arn" {
  description = "Reader Target Group ARN"
  value       = aws_lb_target_group.reader.arn
}

output "writer_target_group_arn" {
  description = "Writer Target Group ARN"
  value       = aws_lb_target_group.writer.arn
}

output "alb_arn_suffix" {
  description = "ALB ARN suffix for CloudWatch metrics (format: app/name/id)"
  # ALB ARN format: arn:aws:elasticloadbalancing:region:account:loadbalancer/app/name/id
  # Extract: app/name/id (everything after loadbalancer/)
  # Use regexreplace to extract suffix after loadbalancer/
  value = replace(aws_lb.main.arn, "/^.*loadbalancer\\//", "")
}
