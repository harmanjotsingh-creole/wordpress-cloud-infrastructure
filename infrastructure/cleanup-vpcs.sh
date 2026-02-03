#!/bin/bash
# Emergency VPC Cleanup Script
# Deletes old wordpress-demo VPCs that are duplicates from failed runs

set -e

echo "🧹 VPC Cleanup - Remove duplicate VPCs from failed runs"
echo "========================================================="
echo ""

AWS_REGION="${AWS_REGION:-us-east-1}"

# Get all wordpress-demo VPCs except the most recent one
echo "📊 Current VPCs:"
aws ec2 describe-vpcs --region "$AWS_REGION" \
  --query 'Vpcs[*].[VpcId,Tags[?Key==`Name`].Value|[0],CidrBlock,IsDefault]' \
  --output table

echo ""
echo "⚠️  AWS VPC Limit: 5 per region"
echo "⚠️  Current count: $(aws ec2 describe-vpcs --region "$AWS_REGION" --query 'length(Vpcs)' --output text)"
echo ""

# Get all non-default wordpress-demo VPCs sorted by creation time (oldest first)
REALWORLD_VPCS=$(aws ec2 describe-vpcs --region "$AWS_REGION" \
  --filters "Name=tag:Name,Values=wordpress-demo-vpc" "Name=isDefault,Values=false" \
  --query 'sort_by(Vpcs, &VpcId)[].VpcId' \
  --output text)

VPC_COUNT=$(echo "$REALWORLD_VPCS" | wc -w | xargs)

echo "🔍 Found $VPC_COUNT wordpress-demo VPC(s)"
echo ""

if [ "$VPC_COUNT" -le 1 ]; then
  echo "✅ Only 1 or 0 wordpress-demo VPCs found. No cleanup needed."
  exit 0
fi

echo "🗑️  Will keep the NEWEST VPC and delete the others"
echo ""

# Keep the last (newest) VPC, delete the rest
VPCS_TO_DELETE=$(echo "$REALWORLD_VPCS" | tr '\t' '\n' | head -n -1)

if [ -z "$VPCS_TO_DELETE" ]; then
  echo "✅ No VPCs to delete"
  exit 0
fi

echo "VPCs to delete:"
for VPC_ID in $VPCS_TO_DELETE; do
  echo "  - $VPC_ID"
done

echo ""
read -p "⚠️  Delete these VPCs? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
  echo "❌ Aborted"
  exit 1
fi

echo ""
echo "🗑️  Deleting old VPCs..."
echo ""

for VPC_ID in $VPCS_TO_DELETE; do
  echo "Deleting VPC: $VPC_ID"
  
  # Delete IGW
  IGW_ID=$(aws ec2 describe-internet-gateways --region "$AWS_REGION" \
    --filters "Name=attachment.vpc-id,Values=$VPC_ID" \
    --query 'InternetGateways[0].InternetGatewayId' --output text 2>/dev/null || echo "")
  
  if [ -n "$IGW_ID" ] && [ "$IGW_ID" != "None" ]; then
    echo "  Detaching IGW: $IGW_ID"
    aws ec2 detach-internet-gateway --region "$AWS_REGION" \
      --internet-gateway-id "$IGW_ID" --vpc-id "$VPC_ID" 2>/dev/null || true
    echo "  Deleting IGW: $IGW_ID"
    aws ec2 delete-internet-gateway --region "$AWS_REGION" \
      --internet-gateway-id "$IGW_ID" 2>/dev/null || true
  fi
  
  # Delete NAT Gateways
  NAT_GWS=$(aws ec2 describe-nat-gateways --region "$AWS_REGION" \
    --filter "Name=vpc-id,Values=$VPC_ID" "Name=state,Values=available,pending" \
    --query 'NatGateways[*].NatGatewayId' --output text 2>/dev/null || echo "")
  
  for NAT_ID in $NAT_GWS; do
    if [ -n "$NAT_ID" ] && [ "$NAT_ID" != "None" ]; then
      echo "  Deleting NAT Gateway: $NAT_ID"
      aws ec2 delete-nat-gateway --region "$AWS_REGION" --nat-gateway-id "$NAT_ID" 2>/dev/null || true
    fi
  done
  
  # Wait for NAT gateways to delete
  if [ -n "$NAT_GWS" ]; then
    echo "  Waiting for NAT Gateways to delete (30s)..."
    sleep 30
  fi
  
  # Delete subnets
  SUBNETS=$(aws ec2 describe-subnets --region "$AWS_REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" \
    --query 'Subnets[*].SubnetId' --output text 2>/dev/null || echo "")
  
  for SUBNET_ID in $SUBNETS; do
    if [ -n "$SUBNET_ID" ] && [ "$SUBNET_ID" != "None" ]; then
      echo "  Deleting Subnet: $SUBNET_ID"
      aws ec2 delete-subnet --region "$AWS_REGION" --subnet-id "$SUBNET_ID" 2>/dev/null || true
    fi
  done
  
  # Delete route tables (except main)
  ROUTE_TABLES=$(aws ec2 describe-route-tables --region "$AWS_REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" \
    --query 'RouteTables[?Associations[0].Main==`false`].RouteTableId' --output text 2>/dev/null || echo "")
  
  for RT_ID in $ROUTE_TABLES; do
    if [ -n "$RT_ID" ] && [ "$RT_ID" != "None" ]; then
      echo "  Deleting Route Table: $RT_ID"
      aws ec2 delete-route-table --region "$AWS_REGION" --route-table-id "$RT_ID" 2>/dev/null || true
    fi
  done
  
  # Delete security groups (except default)
  SGS=$(aws ec2 describe-security-groups --region "$AWS_REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" \
    --query 'SecurityGroups[?GroupName!=`default`].GroupId' --output text 2>/dev/null || echo "")
  
  for SG_ID in $SGS; do
    if [ -n "$SG_ID" ] && [ "$SG_ID" != "None" ]; then
      echo "  Deleting Security Group: $SG_ID"
      aws ec2 delete-security-group --region "$AWS_REGION" --group-id "$SG_ID" 2>/dev/null || true
    fi
  done
  
  # Delete VPC
  echo "  Deleting VPC: $VPC_ID"
  aws ec2 delete-vpc --region "$AWS_REGION" --vpc-id "$VPC_ID" 2>/dev/null || true
  echo "  ✅ VPC $VPC_ID deleted"
  echo ""
done

echo ""
echo "✅ Cleanup complete!"
echo ""
echo "📊 Remaining VPCs:"
aws ec2 describe-vpcs --region "$AWS_REGION" \
  --query 'Vpcs[*].[VpcId,Tags[?Key==`Name`].Value|[0],CidrBlock]' \
  --output table

echo ""
echo "Current VPC count: $(aws ec2 describe-vpcs --region "$AWS_REGION" --query 'length(Vpcs)' --output text)"
