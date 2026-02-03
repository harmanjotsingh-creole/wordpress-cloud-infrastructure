#!/bin/bash
# Verify Infrastructure Creation - AWS Commands
# Run this after Terraform Apply to verify all infrastructure is created

set -e

echo "🔍 Verifying Infrastructure Creation"
echo "===================================="
echo ""

# Configuration
PROFILE=${AWS_PROFILE:-sandbox-20260110172239}
REGION=${AWS_REGION:-us-east-1}
PROJECT_NAME="wordpress-demo"

echo "AWS Profile: $PROFILE"
echo "Region: $REGION"
echo "Project: $PROJECT_NAME"
echo ""

export AWS_PROFILE=$PROFILE
export AWS_DEFAULT_REGION=$REGION

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Get Account ID
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null || echo "N/A")
echo "Account ID: $ACCOUNT_ID"
echo ""

# 1. Verify VPC
echo "📦 Checking VPC..."
VPC_ID=$(aws ec2 describe-vpcs \
  --filters "Name=tag:Name,Values=${PROJECT_NAME}-vpc" \
  --query 'Vpcs[0].VpcId' \
  --output text 2>/dev/null || echo "N/A")

if [ "$VPC_ID" != "None" ] && [ "$VPC_ID" != "N/A" ]; then
  echo -e "${GREEN}✅ VPC found: $VPC_ID${NC}"
  
  # Check subnets
  PUBLIC_SUBNETS=$(aws ec2 describe-subnets \
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Type,Values=Public" \
    --query 'Subnets[*].SubnetId' \
    --output text 2>/dev/null || echo "")
  
  PRIVATE_SUBNETS=$(aws ec2 describe-subnets \
    --filters "Name=vpc-id,Values=$VPC_ID" "Name=tag:Type,Values=Private" \
    --query 'Subnets[*].SubnetId' \
    --output text 2>/dev/null || echo "")
  
  if [ -n "$PUBLIC_SUBNETS" ]; then
    echo -e "${GREEN}✅ Public subnets: $PUBLIC_SUBNETS${NC}"
  else
    echo -e "${YELLOW}⚠️  Public subnets not found${NC}"
  fi
  
  if [ -n "$PRIVATE_SUBNETS" ]; then
    echo -e "${GREEN}✅ Private subnets: $PRIVATE_SUBNETS${NC}"
  else
    echo -e "${YELLOW}⚠️  Private subnets not found${NC}"
  fi
else
  echo -e "${RED}❌ VPC not found${NC}"
fi

echo ""

# 2. Verify ALB
echo "⚖️  Checking Application Load Balancer..."
ALB_ARN=$(aws elbv2 describe-load-balancers \
  --names "${PROJECT_NAME}-alb" \
  --query 'LoadBalancers[0].LoadBalancerArn' \
  --output text 2>/dev/null || echo "N/A")

if [ "$ALB_ARN" != "None" ] && [ "$ALB_ARN" != "N/A" ]; then
  echo -e "${GREEN}✅ ALB found: $ALB_ARN${NC}"
  
  ALB_DNS=$(aws elbv2 describe-load-balancers \
    --names "${PROJECT_NAME}-alb" \
    --query 'LoadBalancers[0].DNSName' \
    --output text 2>/dev/null || echo "N/A")
  
  if [ "$ALB_DNS" != "None" ] && [ "$ALB_DNS" != "N/A" ]; then
    echo -e "${GREEN}✅ ALB DNS: $ALB_DNS${NC}"
    echo -e "${GREEN}   URL: http://$ALB_DNS${NC}"
  fi
  
  # Check Target Groups
  READER_TG=$(aws elbv2 describe-target-groups \
    --names "${PROJECT_NAME}-reader-tg" \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text 2>/dev/null || echo "N/A")
  
  WRITER_TG=$(aws elbv2 describe-target-groups \
    --names "${PROJECT_NAME}-writer-tg" \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text 2>/dev/null || echo "N/A")
  
  if [ "$READER_TG" != "None" ] && [ "$READER_TG" != "N/A" ]; then
    echo -e "${GREEN}✅ Reader Target Group found${NC}"
  else
    echo -e "${YELLOW}⚠️  Reader Target Group not found${NC}"
  fi
  
  if [ "$WRITER_TG" != "None" ] && [ "$WRITER_TG" != "N/A" ]; then
    echo -e "${GREEN}✅ Writer Target Group found${NC}"
  else
    echo -e "${YELLOW}⚠️  Writer Target Group not found${NC}"
  fi
else
  echo -e "${RED}❌ ALB not found${NC}"
fi

echo ""

# 3. Verify EFS
echo "💾 Checking EFS File System..."
EFS_ID=$(aws efs describe-file-systems \
  --creation-token "${PROJECT_NAME}-efs" \
  --query 'FileSystems[0].FileSystemId' \
  --output text 2>/dev/null || \
  aws efs describe-file-systems \
  --query "FileSystems[?Tags[?Key=='Name' && Value=='${PROJECT_NAME}-efs']].FileSystemId | [0]" \
  --output text 2>/dev/null || echo "N/A")

if [ "$EFS_ID" != "None" ] && [ "$EFS_ID" != "N/A" ] && [ -n "$EFS_ID" ]; then
  echo -e "${GREEN}✅ EFS found: $EFS_ID${NC}"
  
  # Check mount targets
  MOUNT_TARGETS=$(aws efs describe-mount-targets \
    --file-system-id "$EFS_ID" \
    --query 'MountTargets[*].MountTargetId' \
    --output text 2>/dev/null || echo "")
  
  if [ -n "$MOUNT_TARGETS" ]; then
    echo -e "${GREEN}✅ Mount targets: $MOUNT_TARGETS${NC}"
  else
    echo -e "${YELLOW}⚠️  Mount targets not found${NC}"
  fi
else
  echo -e "${RED}❌ EFS not found${NC}"
fi

echo ""

# 4. Verify ASGs
echo "📈 Checking Auto Scaling Groups..."
READER_ASG=$(aws autoscaling describe-auto-scaling-groups \
  --query "AutoScalingGroups[?AutoScalingGroupName=='${PROJECT_NAME}-reader-asg'].AutoScalingGroupName | [0]" \
  --output text 2>/dev/null || echo "N/A")

WRITER_ASG=$(aws autoscaling describe-auto-scaling-groups \
  --query "AutoScalingGroups[?AutoScalingGroupName=='${PROJECT_NAME}-writer-asg'].AutoScalingGroupName | [0]" \
  --output text 2>/dev/null || echo "N/A")

if [ "$READER_ASG" != "None" ] && [ "$READER_ASG" != "N/A" ] && [ -n "$READER_ASG" ]; then
  echo -e "${GREEN}✅ Reader ASG found: $READER_ASG${NC}"
  
  READER_INSTANCES=$(aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "$READER_ASG" \
    --query 'AutoScalingGroups[0].Instances | length(@)' \
    --output text 2>/dev/null || echo "0")
  
  echo -e "   Instances: $READER_INSTANCES"
else
  echo -e "${RED}❌ Reader ASG not found${NC}"
fi

if [ "$WRITER_ASG" != "None" ] && [ "$WRITER_ASG" != "N/A" ] && [ -n "$WRITER_ASG" ]; then
  echo -e "${GREEN}✅ Writer ASG found: $WRITER_ASG${NC}"
  
  WRITER_INSTANCES=$(aws autoscaling describe-auto-scaling-groups \
    --auto-scaling-group-names "$WRITER_ASG" \
    --query 'AutoScalingGroups[0].Instances | length(@)' \
    --output text 2>/dev/null || echo "0")
  
  echo -e "   Instances: $WRITER_INSTANCES"
else
  echo -e "${RED}❌ Writer ASG not found${NC}"
fi

echo ""

# 5. Verify EC2 Instances
echo "🖥️  Checking EC2 Instances..."
EC2_INSTANCES=$(aws ec2 describe-instances \
  --filters "Name=tag:ManagedBy,Values=terraform" "Name=instance-state-name,Values=running" \
  --query 'Reservations[*].Instances[*].[InstanceId,Tags[?Key==`Role`].Value|[0],State.Name]' \
  --output table 2>/dev/null || echo "N/A")

if [ "$EC2_INSTANCES" != "N/A" ] && [ -n "$EC2_INSTANCES" ]; then
  echo -e "${GREEN}✅ EC2 Instances found:${NC}"
  echo "$EC2_INSTANCES"
else
  echo -e "${YELLOW}⚠️  No EC2 instances found (may still be launching)${NC}"
fi

echo ""

# 6. Verify Security Groups
echo "🔒 Checking Security Groups..."
ALB_SG=$(aws ec2 describe-security-groups \
  --filters "Name=tag:Name,Values=${PROJECT_NAME}-alb-sg" \
  --query 'SecurityGroups[0].GroupId' \
  --output text 2>/dev/null || echo "N/A")

EC2_SG=$(aws ec2 describe-security-groups \
  --filters "Name=tag:Name,Values=${PROJECT_NAME}-ec2-sg" \
  --query 'SecurityGroups[0].GroupId' \
  --output text 2>/dev/null || echo "N/A")

EFS_SG=$(aws ec2 describe-security-groups \
  --filters "Name=tag:Name,Values=${PROJECT_NAME}-efs-sg" \
  --query 'SecurityGroups[0].GroupId' \
  --output text 2>/dev/null || echo "N/A")

if [ "$ALB_SG" != "None" ] && [ "$ALB_SG" != "N/A" ]; then
  echo -e "${GREEN}✅ ALB Security Group: $ALB_SG${NC}"
else
  echo -e "${RED}❌ ALB Security Group not found${NC}"
fi

if [ "$EC2_SG" != "None" ] && [ "$EC2_SG" != "N/A" ]; then
  echo -e "${GREEN}✅ EC2 Security Group: $EC2_SG${NC}"
else
  echo -e "${RED}❌ EC2 Security Group not found${NC}"
fi

if [ "$EFS_SG" != "None" ] && [ "$EFS_SG" != "N/A" ]; then
  echo -e "${GREEN}✅ EFS Security Group: $EFS_SG${NC}"
else
  echo -e "${RED}❌ EFS Security Group not found${NC}"
fi

echo ""

# 7. Verify Parameter Store
echo "🔐 Checking Parameter Store..."
JWT_PARAM=$(aws ssm get-parameter \
  --name "/${PROJECT_NAME}/JWT_SECRET" \
  --query 'Parameter.Name' \
  --output text 2>/dev/null || echo "N/A")

if [ "$JWT_PARAM" != "None" ] && [ "$JWT_PARAM" != "N/A" ]; then
  echo -e "${GREEN}✅ JWT_SECRET parameter found: $JWT_PARAM${NC}"
else
  echo -e "${RED}❌ JWT_SECRET parameter not found${NC}"
fi

echo ""

# 8. Verify CloudWatch Log Groups
echo "📊 Checking CloudWatch Log Groups..."
SYSTEM_LOG=$(aws logs describe-log-groups \
  --log-group-name-prefix "/aws/ec2/${PROJECT_NAME}-api/system" \
  --query 'logGroups[0].logGroupName' \
  --output text 2>/dev/null || echo "N/A")

DOCKER_LOG=$(aws logs describe-log-groups \
  --log-group-name-prefix "/aws/ec2/${PROJECT_NAME}-api/docker" \
  --query 'logGroups[0].logGroupName' \
  --output text 2>/dev/null || echo "N/A")

if [ "$SYSTEM_LOG" != "None" ] && [ "$SYSTEM_LOG" != "N/A" ]; then
  echo -e "${GREEN}✅ System Log Group found: $SYSTEM_LOG${NC}"
else
  echo -e "${YELLOW}⚠️  System Log Group not found${NC}"
fi

if [ "$DOCKER_LOG" != "None" ] && [ "$DOCKER_LOG" != "N/A" ]; then
  echo -e "${GREEN}✅ Docker Log Group found: $DOCKER_LOG${NC}"
else
  echo -e "${YELLOW}⚠️  Docker Log Group not found${NC}"
fi

# Check Dashboard
DASHBOARD=$(aws cloudwatch list-dashboards \
  --dashboard-name-prefix "${PROJECT_NAME}-dashboard" \
  --query 'DashboardEntries[0].DashboardName' \
  --output text 2>/dev/null || echo "N/A")

if [ "$DASHBOARD" != "None" ] && [ "$DASHBOARD" != "N/A" ]; then
  echo -e "${GREEN}✅ CloudWatch Dashboard found: $DASHBOARD${NC}"
else
  echo -e "${YELLOW}⚠️  CloudWatch Dashboard not found${NC}"
fi

echo ""

# 9. Verify IAM Roles
echo "👤 Checking IAM Roles..."
IAM_ROLE=$(aws iam get-role \
  --role-name "${PROJECT_NAME}-ec2-instance-role" \
  --query 'Role.RoleName' \
  --output text 2>/dev/null || echo "N/A")

if [ "$IAM_ROLE" != "None" ] && [ "$IAM_ROLE" != "N/A" ]; then
  echo -e "${GREEN}✅ EC2 Instance Role found: $IAM_ROLE${NC}"
else
  echo -e "${RED}❌ EC2 Instance Role not found${NC}"
fi

IAM_PROFILE=$(aws iam get-instance-profile \
  --instance-profile-name "${PROJECT_NAME}-ec2-instance-profile" \
  --query 'InstanceProfile.InstanceProfileName' \
  --output text 2>/dev/null || echo "N/A")

if [ "$IAM_PROFILE" != "None" ] && [ "$IAM_PROFILE" != "N/A" ]; then
  echo -e "${GREEN}✅ EC2 Instance Profile found: $IAM_PROFILE${NC}"
else
  echo -e "${RED}❌ EC2 Instance Profile not found${NC}"
fi

echo ""

# 10. Verify S3 Buckets
echo "🪣 Checking S3 Buckets..."
STATE_BUCKET=$(aws s3api head-bucket \
  --bucket "wordpress-demo-state-${ACCOUNT_ID}" 2>/dev/null && echo "exists" || echo "not found")

ANSIBLE_BUCKET=$(aws s3api head-bucket \
  --bucket "wordpress-demo-wordpress-demo-ansible-${ACCOUNT_ID}" 2>/dev/null && echo "exists" || echo "not found")

BACKUPS_BUCKET=$(aws s3api head-bucket \
  --bucket "wordpress-demo-wordpress-demo-backups-${ACCOUNT_ID}" 2>/dev/null && echo "exists" || echo "not found")

if [ "$STATE_BUCKET" = "exists" ]; then
  echo -e "${GREEN}✅ State bucket exists: wordpress-demo-state-${ACCOUNT_ID}${NC}"
else
  echo -e "${RED}❌ State bucket not found${NC}"
fi

if [ "$ANSIBLE_BUCKET" = "exists" ]; then
  echo -e "${GREEN}✅ Ansible bucket exists: wordpress-demo-wordpress-demo-ansible-${ACCOUNT_ID}${NC}"
else
  echo -e "${RED}❌ Ansible bucket not found${NC}"
fi

if [ "$BACKUPS_BUCKET" = "exists" ]; then
  echo -e "${GREEN}✅ Backups bucket exists: wordpress-demo-wordpress-demo-backups-${ACCOUNT_ID}${NC}"
else
  echo -e "${YELLOW}⚠️  Backups bucket not found (may be created by Terraform)${NC}"
fi

echo ""
echo "===================================="
echo "✅ Infrastructure verification complete!"
echo ""
echo "📋 Summary:"
echo "   Check the output above for ✅ (success) or ❌ (not found)"
echo "   If all items show ✅, infrastructure is created successfully!"
echo ""
