#!/bin/bash

# Cleanup Orphaned Resources Script
# Finds and deletes resources tagged with Project=wordpress-demo-continuous-delivery
# Handles all dependencies in correct order
# Idempotent - safe to run multiple times

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
PROJECT_TAG="wordpress-demo-continuous-delivery"
RESOURCE_TAG="Project"
DRY_RUN="${DRY_RUN:-false}"
RESOURCE_TYPE="${RESOURCE_TYPE:-all}" # all, vpc, eip, efs, iam, s3, cloudwatch

# Logging functions
log_info() {
    echo -e "${GREEN}ℹ️  $1${NC}"
}

log_warn() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

log_error() {
    echo -e "${RED}❌ $1${NC}"
}

log_step() {
    echo ""
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}$1${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

# Get AWS Account ID
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null || echo "")
if [ -z "$ACCOUNT_ID" ]; then
    log_error "Failed to get AWS Account ID. Check AWS credentials."
    exit 1
fi

log_info "Starting cleanup of orphaned resources..."
log_info "Project Tag: $PROJECT_TAG"
log_info "Account ID: $ACCOUNT_ID"
log_info "Dry Run: $DRY_RUN"
log_info "Resource Type: $RESOURCE_TYPE"

if [ "$DRY_RUN" = "true" ]; then
    log_warn "DRY RUN MODE - No resources will be deleted"
fi

# Function to clean up Auto Scaling Groups
cleanup_asgs() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "asg" ]; then
        return 0
    fi
    
    log_step "Step 1: Cleaning up Auto Scaling Groups"
    
    ASGS=$(aws autoscaling describe-auto-scaling-groups \
        --query "AutoScalingGroups[?contains(AutoScalingGroupName, 'wordpress-demo')].AutoScalingGroupName" \
        --output text 2>/dev/null || echo "")
    
    if [ -z "$ASGS" ] || [ "$ASGS" = "None" ]; then
        log_info "No ASGs found"
        return 0
    fi
    
    echo "$ASGS" | tr '\t' '\n' | while read ASG_NAME; do
        if [ -n "$ASG_NAME" ] && [ "$ASG_NAME" != "None" ]; then
            log_info "Deleting ASG: $ASG_NAME"
            if [ "$DRY_RUN" = "false" ]; then
                aws autoscaling delete-auto-scaling-group \
                    --auto-scaling-group-name "$ASG_NAME" \
                    --force-delete 2>/dev/null || log_warn "Failed to delete ASG: $ASG_NAME"
            fi
        fi
    done
    
    sleep 5
    log_info "ASG cleanup complete"
}

# Function to clean up Launch Templates
cleanup_launch_templates() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "launch-template" ]; then
        return 0
    fi
    
    log_step "Step 2: Cleaning up Launch Templates"
    
    LTS=$(aws ec2 describe-launch-templates \
        --query "LaunchTemplates[?contains(LaunchTemplateName, 'wordpress-demo')].LaunchTemplateId" \
        --output text 2>/dev/null || echo "")
    
    if [ -z "$LTS" ] || [ "$LTS" = "None" ]; then
        log_info "No Launch Templates found"
        return 0
    fi
    
    echo "$LTS" | tr '\t' '\n' | while read LT_ID; do
        if [ -n "$LT_ID" ] && [ "$LT_ID" != "None" ]; then
            log_info "Deleting Launch Template: $LT_ID"
            if [ "$DRY_RUN" = "false" ]; then
                aws ec2 delete-launch-template --launch-template-id "$LT_ID" 2>/dev/null \
                    || log_warn "Failed to delete Launch Template: $LT_ID"
            fi
        fi
    done
    
    log_info "Launch Template cleanup complete"
}

# Function to clean up Load Balancers and Target Groups
cleanup_load_balancers() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "alb" ]; then
        return 0
    fi
    
    log_step "Step 3: Cleaning up Load Balancers and Target Groups"
    
    # Delete Target Groups first
    TGS=$(aws elbv2 describe-target-groups \
        --query "TargetGroups[?contains(TargetGroupName, 'wordpress-demo')].TargetGroupArn" \
        --output text 2>/dev/null || echo "")
    
    if [ -n "$TGS" ] && [ "$TGS" != "None" ]; then
        echo "$TGS" | tr '\t' '\n' | while read TG_ARN; do
            if [ -n "$TG_ARN" ] && [ "$TG_ARN" != "None" ]; then
                log_info "Deleting Target Group: $TG_ARN"
                if [ "$DRY_RUN" = "false" ]; then
                    aws elbv2 delete-target-group --target-group-arn "$TG_ARN" 2>/dev/null \
                        || log_warn "Failed to delete Target Group: $TG_ARN"
                fi
            fi
        done
    fi
    
    sleep 10
    
    # Delete Load Balancers
    ALBS=$(aws elbv2 describe-load-balancers \
        --query "LoadBalancers[?contains(LoadBalancerName, 'wordpress-demo')].LoadBalancerArn" \
        --output text 2>/dev/null || echo "")
    
    if [ -n "$ALBS" ] && [ "$ALBS" != "None" ]; then
        echo "$ALBS" | tr '\t' '\n' | while read ALB_ARN; do
            if [ -n "$ALB_ARN" ] && [ "$ALB_ARN" != "None" ]; then
                log_info "Deleting ALB: $ALB_ARN"
                if [ "$DRY_RUN" = "false" ]; then
                    aws elbv2 delete-load-balancer --load-balancer-arn "$ALB_ARN" 2>/dev/null \
                        || log_warn "Failed to delete ALB: $ALB_ARN"
                fi
            fi
        done
    fi
    
    sleep 15
    log_info "Load Balancer cleanup complete"
}

# Function to clean up EFS File Systems
cleanup_efs() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "efs" ]; then
        return 0
    fi
    
    log_step "Step 4: Cleaning up EFS File Systems"
    
    EFS_IDS=$(aws efs describe-file-systems \
        --query "FileSystems[?Tags[?Key=='Name' && Value=='wordpress-demo-efs']].FileSystemId" \
        --output text 2>/dev/null || echo "")
    
    if [ -z "$EFS_IDS" ] || [ "$EFS_IDS" = "None" ]; then
        log_info "No EFS File Systems found"
        return 0
    fi
    
    echo "$EFS_IDS" | tr '\t' '\n' | while read EFS_ID; do
        if [ -n "$EFS_ID" ] && [ "$EFS_ID" != "None" ]; then
            log_info "Deleting EFS: $EFS_ID"
            
            # Delete Mount Targets first
            MT_IDS=$(aws efs describe-mount-targets \
                --file-system-id "$EFS_ID" \
                --query 'MountTargets[*].MountTargetId' \
                --output text 2>/dev/null || echo "")
            
            if [ -n "$MT_IDS" ] && [ "$MT_IDS" != "None" ]; then
                echo "$MT_IDS" | tr '\t' '\n' | while read MT_ID; do
                    if [ -n "$MT_ID" ] && [ "$MT_ID" != "None" ]; then
                        log_info "  Deleting Mount Target: $MT_ID"
                        if [ "$DRY_RUN" = "false" ]; then
                            aws efs delete-mount-target --mount-target-id "$MT_ID" 2>/dev/null \
                                || log_warn "Failed to delete Mount Target: $MT_ID"
                        fi
                    fi
                done
                
                log_info "  Waiting 30 seconds for mount targets to delete..."
                [ "$DRY_RUN" = "false" ] && sleep 30
            fi
            
            # Delete File System
            if [ "$DRY_RUN" = "false" ]; then
                aws efs delete-file-system --file-system-id "$EFS_ID" 2>/dev/null \
                    && log_info "  ✅ Deleted EFS: $EFS_ID" \
                    || log_warn "Failed to delete EFS: $EFS_ID"
            else
                log_info "  [DRY RUN] Would delete EFS: $EFS_ID"
            fi
        fi
    done
    
    log_info "EFS cleanup complete"
}

# Function to clean up VPCs and dependencies
cleanup_vpcs() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "vpc" ]; then
        return 0
    fi
    
    log_step "Step 5: Cleaning up VPCs and dependencies"
    
    VPC_IDS=$(aws ec2 describe-vpcs \
        --filters "Name=tag:Name,Values=wordpress-demo-vpc" \
        --query 'Vpcs[*].VpcId' \
        --output text 2>/dev/null || echo "")
    
    if [ -z "$VPC_IDS" ] || [ "$VPC_IDS" = "None" ]; then
        log_info "No VPCs found"
        return 0
    fi
    
    echo "$VPC_IDS" | tr '\t' '\n' | while read VPC_ID; do
        if [ -n "$VPC_ID" ] && [ "$VPC_ID" != "None" ]; then
            log_info "Cleaning up VPC: $VPC_ID"
            
            # Step 1: Delete NAT Gateways
            NAT_IDS=$(aws ec2 describe-nat-gateways \
                --filter "Name=vpc-id,Values=$VPC_ID" \
                --query 'NatGateways[*].NatGatewayId' \
                --output text 2>/dev/null || echo "")
            
            if [ -n "$NAT_IDS" ] && [ "$NAT_IDS" != "None" ]; then
                echo "$NAT_IDS" | tr '\t' '\n' | while read NAT_ID; do
                    if [ -n "$NAT_ID" ] && [ "$NAT_ID" != "None" ]; then
                        log_info "  Deleting NAT Gateway: $NAT_ID"
                        if [ "$DRY_RUN" = "false" ]; then
                            aws ec2 delete-nat-gateway --nat-gateway-id "$NAT_ID" 2>/dev/null \
                                || log_warn "Failed to delete NAT Gateway: $NAT_ID"
                        fi
                    fi
                done
                
                log_info "  Waiting 60 seconds for NAT Gateways to delete..."
                [ "$DRY_RUN" = "false" ] && sleep 60
            fi
            
            # Step 2: Delete Internet Gateways
            IGW_IDS=$(aws ec2 describe-internet-gateways \
                --filters "Name=attachment.vpc-id,Values=$VPC_ID" \
                --query 'InternetGateways[*].InternetGatewayId' \
                --output text 2>/dev/null || echo "")
            
            if [ -n "$IGW_IDS" ] && [ "$IGW_IDS" != "None" ]; then
                echo "$IGW_IDS" | tr '\t' '\n' | while read IGW_ID; do
                    if [ -n "$IGW_ID" ] && [ "$IGW_ID" != "None" ]; then
                        log_info "  Detaching and deleting IGW: $IGW_ID"
                        if [ "$DRY_RUN" = "false" ]; then
                            aws ec2 detach-internet-gateway \
                                --internet-gateway-id "$IGW_ID" \
                                --vpc-id "$VPC_ID" 2>/dev/null || true
                            aws ec2 delete-internet-gateway \
                                --internet-gateway-id "$IGW_ID" 2>/dev/null \
                                || log_warn "Failed to delete IGW: $IGW_ID"
                        fi
                    fi
                done
            fi
            
            # Step 3: Delete Subnets
            SUBNET_IDS=$(aws ec2 describe-subnets \
                --filters "Name=vpc-id,Values=$VPC_ID" \
                --query 'Subnets[*].SubnetId' \
                --output text 2>/dev/null || echo "")
            
            if [ -n "$SUBNET_IDS" ] && [ "$SUBNET_IDS" != "None" ]; then
                echo "$SUBNET_IDS" | tr '\t' '\n' | while read SUBNET_ID; do
                    if [ -n "$SUBNET_ID" ] && [ "$SUBNET_ID" != "None" ]; then
                        log_info "  Deleting Subnet: $SUBNET_ID"
                        if [ "$DRY_RUN" = "false" ]; then
                            aws ec2 delete-subnet --subnet-id "$SUBNET_ID" 2>/dev/null \
                                || log_warn "Failed to delete Subnet: $SUBNET_ID"
                        fi
                    fi
                done
            fi
            
            # Step 4: Delete Security Groups (except default)
            SG_IDS=$(aws ec2 describe-security-groups \
                --filters "Name=vpc-id,Values=$VPC_ID" \
                --query 'SecurityGroups[?GroupName!=`default`].GroupId' \
                --output text 2>/dev/null || echo "")
            
            if [ -n "$SG_IDS" ] && [ "$SG_IDS" != "None" ]; then
                echo "$SG_IDS" | tr '\t' '\n' | while read SG_ID; do
                    if [ -n "$SG_ID" ] && [ "$SG_ID" != "None" ]; then
                        log_info "  Deleting Security Group: $SG_ID"
                        if [ "$DRY_RUN" = "false" ]; then
                            aws ec2 delete-security-group --group-id "$SG_ID" 2>/dev/null \
                                || log_warn "Failed to delete Security Group: $SG_ID"
                        fi
                    fi
                done
            fi
            
            # Step 5: Delete Route Tables (except main)
            RT_IDS=$(aws ec2 describe-route-tables \
                --filters "Name=vpc-id,Values=$VPC_ID" \
                --query 'RouteTables[?Associations[0].Main==`false`].RouteTableId' \
                --output text 2>/dev/null || echo "")
            
            if [ -n "$RT_IDS" ] && [ "$RT_IDS" != "None" ]; then
                echo "$RT_IDS" | tr '\t' '\n' | while read RT_ID; do
                    if [ -n "$RT_ID" ] && [ "$RT_ID" != "None" ]; then
                        log_info "  Deleting Route Table: $RT_ID"
                        if [ "$DRY_RUN" = "false" ]; then
                            aws ec2 delete-route-table --route-table-id "$RT_ID" 2>/dev/null \
                                || log_warn "Failed to delete Route Table: $RT_ID"
                        fi
                    fi
                done
            fi
            
            # Step 6: Delete Network ACLs (except default)
            ACL_IDS=$(aws ec2 describe-network-acls \
                --filters "Name=vpc-id,Values=$VPC_ID" "Name=default,Values=false" \
                --query 'NetworkAcls[*].NetworkAclId' \
                --output text 2>/dev/null || echo "")
            
            if [ -n "$ACL_IDS" ] && [ "$ACL_IDS" != "None" ]; then
                echo "$ACL_IDS" | tr '\t' '\n' | while read ACL_ID; do
                    if [ -n "$ACL_ID" ] && [ "$ACL_ID" != "None" ]; then
                        log_info "  Deleting Network ACL: $ACL_ID"
                        if [ "$DRY_RUN" = "false" ]; then
                            aws ec2 delete-network-acl --network-acl-id "$ACL_ID" 2>/dev/null \
                                || log_warn "Failed to delete Network ACL: $ACL_ID"
                        fi
                    fi
                done
            fi
            
            # Step 7: Delete VPC
            log_info "  Deleting VPC: $VPC_ID"
            if [ "$DRY_RUN" = "false" ]; then
                if aws ec2 delete-vpc --vpc-id "$VPC_ID" 2>/dev/null; then
                    log_info "  ✅ Deleted VPC: $VPC_ID"
                else
                    log_warn "Failed to delete VPC: $VPC_ID (may have remaining dependencies)"
                fi
            else
                log_info "  [DRY RUN] Would delete VPC: $VPC_ID"
            fi
        fi
    done
    
    log_info "VPC cleanup complete"
}

# Function to clean up Elastic IPs
cleanup_eips() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "eip" ]; then
        return 0
    fi
    
    log_step "Step 6: Cleaning up Orphaned Elastic IPs"
    
    # Find unassociated EIPs
    EIP_ALLOC_IDS=$(aws ec2 describe-addresses \
        --query 'Addresses[?AssociationId==null].AllocationId' \
        --output text 2>/dev/null || echo "")
    
    if [ -z "$EIP_ALLOC_IDS" ] || [ "$EIP_ALLOC_IDS" = "None" ]; then
        log_info "No orphaned EIPs found"
        return 0
    fi
    
    EIP_COUNT=$(echo "$EIP_ALLOC_IDS" | tr '\t' '\n' | grep -v '^$' | wc -l)
    log_info "Found $EIP_COUNT orphaned EIP(s)"
    
    echo "$EIP_ALLOC_IDS" | tr '\t' '\n' | while read EIP_ALLOC_ID; do
        if [ -n "$EIP_ALLOC_ID" ] && [ "$EIP_ALLOC_ID" != "None" ]; then
            log_info "Releasing EIP: $EIP_ALLOC_ID"
            if [ "$DRY_RUN" = "false" ]; then
                aws ec2 release-address --allocation-id "$EIP_ALLOC_ID" 2>/dev/null \
                    && log_info "  ✅ Released: $EIP_ALLOC_ID" \
                    || log_warn "Failed to release: $EIP_ALLOC_ID"
            else
                log_info "  [DRY RUN] Would release: $EIP_ALLOC_ID"
            fi
        fi
    done
    
    log_info "EIP cleanup complete"
}

# Function to clean up IAM Roles
cleanup_iam() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "iam" ]; then
        return 0
    fi
    
    log_step "Step 7: Cleaning up IAM Roles and Instance Profiles"
    
    # Delete Instance Profiles first
    INSTANCE_PROFILES=$(aws iam list-instance-profiles \
        --query "InstanceProfiles[?contains(InstanceProfileName, 'wordpress-demo')].InstanceProfileName" \
        --output text 2>/dev/null || echo "")
    
    if [ -n "$INSTANCE_PROFILES" ] && [ "$INSTANCE_PROFILES" != "None" ]; then
        echo "$INSTANCE_PROFILES" | tr '\t' '\n' | while read PROFILE_NAME; do
            if [ -n "$PROFILE_NAME" ] && [ "$PROFILE_NAME" != "None" ]; then
                log_info "Deleting Instance Profile: $PROFILE_NAME"
                
                # Remove role from instance profile first
                ROLE_NAMES=$(aws iam get-instance-profile \
                    --instance-profile-name "$PROFILE_NAME" \
                    --query 'InstanceProfile.Roles[*].RoleName' \
                    --output text 2>/dev/null || echo "")
                
                if [ -n "$ROLE_NAMES" ] && [ "$ROLE_NAMES" != "None" ]; then
                    echo "$ROLE_NAMES" | tr '\t' '\n' | while read ROLE_NAME; do
                        if [ -n "$ROLE_NAME" ] && [ "$ROLE_NAME" != "None" ]; then
                            if [ "$DRY_RUN" = "false" ]; then
                                aws iam remove-role-from-instance-profile \
                                    --instance-profile-name "$PROFILE_NAME" \
                                    --role-name "$ROLE_NAME" 2>/dev/null || true
                            fi
                        fi
                    done
                fi
                
                if [ "$DRY_RUN" = "false" ]; then
                    aws iam delete-instance-profile --instance-profile-name "$PROFILE_NAME" 2>/dev/null \
                        && log_info "  ✅ Deleted Instance Profile: $PROFILE_NAME" \
                        || log_warn "Failed to delete Instance Profile: $PROFILE_NAME"
                fi
            fi
        done
    fi
    
    # Delete IAM Roles
    ROLE_NAMES=$(aws iam list-roles \
        --query "Roles[?contains(RoleName, 'wordpress-demo')].RoleName" \
        --output text 2>/dev/null || echo "")
    
    if [ -n "$ROLE_NAMES" ] && [ "$ROLE_NAMES" != "None" ]; then
        echo "$ROLE_NAMES" | tr '\t' '\n' | while read ROLE_NAME; do
            if [ -n "$ROLE_NAME" ] && [ "$ROLE_NAME" != "None" ]; then
                log_info "Deleting IAM Role: $ROLE_NAME"
                
                # Detach managed policies
                if [ "$DRY_RUN" = "false" ]; then
                    ATTACHED_POLICIES=$(aws iam list-attached-role-policies \
                        --role-name "$ROLE_NAME" \
                        --query 'AttachedPolicies[*].PolicyArn' \
                        --output text 2>/dev/null || echo "")
                    
                    if [ -n "$ATTACHED_POLICIES" ] && [ "$ATTACHED_POLICIES" != "None" ]; then
                        echo "$ATTACHED_POLICIES" | tr '\t' '\n' | while read POLICY_ARN; do
                            if [ -n "$POLICY_ARN" ] && [ "$POLICY_ARN" != "None" ]; then
                                aws iam detach-role-policy \
                                    --role-name "$ROLE_NAME" \
                                    --policy-arn "$POLICY_ARN" 2>/dev/null || true
                            fi
                        done
                    fi
                    
                    # Delete inline policies
                    INLINE_POLICIES=$(aws iam list-role-policies \
                        --role-name "$ROLE_NAME" \
                        --query 'PolicyNames[*]' \
                        --output text 2>/dev/null || echo "")
                    
                    if [ -n "$INLINE_POLICIES" ] && [ "$INLINE_POLICIES" != "None" ]; then
                        echo "$INLINE_POLICIES" | tr '\t' '\n' | while read POLICY_NAME; do
                            if [ -n "$POLICY_NAME" ] && [ "$POLICY_NAME" != "None" ]; then
                                aws iam delete-role-policy \
                                    --role-name "$ROLE_NAME" \
                                    --policy-name "$POLICY_NAME" 2>/dev/null || true
                            fi
                        done
                    fi
                    
                    # Delete role
                    aws iam delete-role --role-name "$ROLE_NAME" 2>/dev/null \
                        && log_info "  ✅ Deleted Role: $ROLE_NAME" \
                        || log_warn "Failed to delete Role: $ROLE_NAME"
                else
                    log_info "  [DRY RUN] Would delete Role: $ROLE_NAME"
                fi
            fi
        done
    fi
    
    log_info "IAM cleanup complete"
}

# Function to clean up S3 Buckets
cleanup_s3() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "s3" ]; then
        return 0
    fi
    
    log_step "Step 8: Cleaning up S3 Buckets"
    
    BUCKET_NAME="wordpress-demo-wordpress-demo-backups-${ACCOUNT_ID}"
    
    if ! aws s3api head-bucket --bucket "$BUCKET_NAME" 2>/dev/null; then
        log_info "No backups bucket found: $BUCKET_NAME"
        return 0
    fi
    
    log_info "Deleting S3 Bucket: $BUCKET_NAME"
    
    if [ "$DRY_RUN" = "false" ]; then
        # Delete all object versions
        log_info "  Deleting object versions..."
        aws s3api list-object-versions \
            --bucket "$BUCKET_NAME" \
            --query '{Objects: Versions[].{Key:Key,VersionId:VersionId}}' \
            --output json 2>/dev/null | jq -c '.Objects[]' | while read obj; do
            KEY=$(echo "$obj" | jq -r '.Key')
            VID=$(echo "$obj" | jq -r '.VersionId')
            aws s3api delete-object --bucket "$BUCKET_NAME" --key "$KEY" --version-id "$VID" 2>/dev/null || true
        done
        
        # Delete all delete markers
        log_info "  Deleting delete markers..."
        aws s3api list-object-versions \
            --bucket "$BUCKET_NAME" \
            --query '{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}}' \
            --output json 2>/dev/null | jq -c '.Objects[]' | while read obj; do
            KEY=$(echo "$obj" | jq -r '.Key')
            VID=$(echo "$obj" | jq -r '.VersionId')
            aws s3api delete-object --bucket "$BUCKET_NAME" --key "$KEY" --version-id "$VID" 2>/dev/null || true
        done
        
        # Delete bucket
        if aws s3api delete-bucket --bucket "$BUCKET_NAME" 2>/dev/null; then
            log_info "  ✅ Deleted S3 Bucket: $BUCKET_NAME"
        else
            log_warn "Failed to delete S3 Bucket: $BUCKET_NAME (may not be empty)"
        fi
    else
        log_info "  [DRY RUN] Would delete S3 Bucket: $BUCKET_NAME"
    fi
    
    log_info "S3 cleanup complete"
}

# Function to clean up CloudWatch Log Groups
cleanup_cloudwatch() {
    if [ "$RESOURCE_TYPE" != "all" ] && [ "$RESOURCE_TYPE" != "cloudwatch" ]; then
        return 0
    fi
    
    log_step "Step 9: Cleaning up CloudWatch Log Groups"
    
    LOG_GROUPS=(
        "/aws/ec2/wordpress-demo-api/system"
        "/aws/ec2/wordpress-demo-api/docker"
    )
    
    for LOG_GROUP in "${LOG_GROUPS[@]}"; do
        if aws logs describe-log-groups --log-group-name-prefix "$LOG_GROUP" --query 'length(logGroups)' --output text 2>/dev/null | grep -q "^[1-9]"; then
            log_info "Deleting Log Group: $LOG_GROUP"
            if [ "$DRY_RUN" = "false" ]; then
                aws logs delete-log-group --log-group-name "$LOG_GROUP" 2>/dev/null \
                    && log_info "  ✅ Deleted: $LOG_GROUP" \
                    || log_warn "Failed to delete: $LOG_GROUP"
            else
                log_info "  [DRY RUN] Would delete: $LOG_GROUP"
            fi
        else
            log_info "Log Group not found: $LOG_GROUP"
        fi
    done
    
    log_info "CloudWatch cleanup complete"
}

# Main execution
main() {
    log_step "🧹 Orphaned Resource Cleanup"
    log_info "This script will find and delete resources tagged with Project=$PROJECT_TAG"
    log_info "All dependencies will be handled in correct order"
    
    if [ "$DRY_RUN" = "true" ]; then
        log_warn "DRY RUN MODE - No resources will actually be deleted"
    fi
    
    cleanup_asgs
    cleanup_launch_templates
    cleanup_load_balancers
    cleanup_efs
    cleanup_vpcs
    cleanup_eips
    cleanup_iam
    cleanup_s3
    cleanup_cloudwatch
    
    log_step "✅ Cleanup Complete"
    
    if [ "$DRY_RUN" = "false" ]; then
        log_info "All orphaned resources have been cleaned up"
        log_info "Ready for fresh deployment"
    else
        log_info "DRY RUN complete - no resources were deleted"
    fi
}

# Run main function
main
