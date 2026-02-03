# Terraform Cleanup Configuration
# This is a separate Terraform config to clean up duplicate/orphaned resources
# Run this ONCE before the main infrastructure deployment if you have duplicates

terraform {
  required_version = ">= 1.6.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "wordpress-demo"
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

provider "aws" {
  region = var.aws_region
}

# Data source to find all WordPress Demo NAT EIPs
data "aws_eips" "wordpress-demo_nat" {
  tags = {
    Project = var.project_name
  }

  filter {
    name   = "tag:Name"
    values = ["${var.project_name}-nat-eip-*"]
  }
}

# Locals to identify duplicates
locals {
  # Group EIPs by name tag
  eips_by_name = {
    for eip in data.aws_eips.wordpress-demo_nat.addresses :
    lookup(eip.tags, "Name", "unknown") => eip...
  }
  
  # Find EIPs to keep (newest one per name)
  eips_to_keep = {
    for name, eips in local.eips_by_name :
    name => [
      for eip in eips :
      eip.id if eip.association_id != null || eip.association_id != ""
    ]
  }
  
  # Find unassociated (orphaned) EIPs
  orphaned_eips = [
    for eip in data.aws_eips.wordpress-demo_nat.addresses :
    eip.id if(eip.association_id == null || eip.association_id == "")
  ]
  
  # Summary
  total_eips     = length(data.aws_eips.wordpress-demo_nat.allocation_ids)
  orphaned_count = length(local.orphaned_eips)
  in_use_count   = local.total_eips - local.orphaned_count
}

# Output the cleanup plan
output "cleanup_summary" {
  description = "Summary of EIPs to clean up"
  value = {
    total_eips           = local.total_eips
    in_use_eips          = local.in_use_count
    orphaned_eips        = local.orphaned_count
    orphaned_eip_ids     = local.orphaned_eips
    eips_by_name         = { for k, v in local.eips_by_name : k => length(v) }
  }
}

output "cleanup_instructions" {
  description = "Manual cleanup instructions (if orphaned EIPs found)"
  value = local.orphaned_count > 0 ? <<-EOT
    Found ${local.orphaned_count} orphaned EIP(s) to clean up:
    
    ${join("\n    ", [for id in local.orphaned_eips : "aws ec2 release-address --allocation-id ${id}"])}
    
    Or run: terraform apply -target=null_resource.cleanup_eips -auto-approve
  EOT : "✅ No orphaned EIPs found. All EIPs are in use."
}

# Null resource to clean up orphaned EIPs
# This will only run when orphaned EIPs are detected
resource "null_resource" "cleanup_eips" {
  count = local.orphaned_count

  triggers = {
    eip_id = local.orphaned_eips[count.index]
  }

  provisioner "local-exec" {
    command = <<-EOT
      echo "Releasing orphaned EIP: ${self.triggers.eip_id}"
      aws ec2 release-address \
        --allocation-id ${self.triggers.eip_id} \
        --region ${var.aws_region} 2>/dev/null || true
    EOT
  }
}

output "next_steps" {
  description = "What to do after cleanup"
  value = <<-EOT
    After cleanup:
    1. Verify EIP count: aws ec2 describe-addresses --region ${var.aws_region}
    2. Return to main infrastructure: cd ../
    3. Run Terraform: terraform plan
    
    The main infrastructure will now reuse existing EIPs or create new ones as needed.
  EOT
}
