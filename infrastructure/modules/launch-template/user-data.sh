#!/bin/bash
# EC2 User Data Script - Amazon Linux 2023 version
# This script runs on EC2 instance boot to configure the instance

set -e

# Log all output to /var/log/user-data.log
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

echo "🚀 Starting EC2 instance configuration (Amazon Linux 2023)..."
echo "Timestamp: $(date)"

# Variables from Terraform
ansible_bucket="${ansible_bucket}"
docker_image_uri="${docker_image_uri}"
aws_region="${aws_region}"
efs_file_system_id="${efs_file_system_id}"
efs_dns_name="${efs_dns_name}"
jwt_secret_parameter="${jwt_secret_parameter}"

# ============================================================================
# Wait for Network Connectivity
# ============================================================================
echo "🌐 Waiting for internet connectivity..."
MAX_WAIT=300
ELAPSED=0
while [ $ELAPSED -lt $MAX_WAIT ]; do
  if curl -s -m 5 --head http://www.amazon.com >/dev/null 2>&1; then
    echo "✅ Internet connectivity established."
    break
  fi
  sleep 5
  ELAPSED=$((ELAPSED + 5))
done

# ============================================================================
# Install Requirements (Native AL2023 Packages)
# ============================================================================
echo "📦 Installing prerequisites..."
dnf update -y
dnf install -y python3-pip amazon-efs-utils git docker

# Start and enable Docker
systemctl start docker
systemctl enable docker
usermod -a -G docker ec2-user

# Install Ansible
echo "📦 Installing Ansible..."
pip3 install ansible boto3

# ============================================================================
# AWS Operations
# ============================================================================
echo "🔧 Configuring AWS CLI..."
aws configure set region "$aws_region"

echo "🔐 Retrieving JWT_SECRET..."
JWT_SECRET=$(aws ssm get-parameter \
  --name "$jwt_secret_parameter" \
  --with-decryption \
  --region "$aws_region" \
  --query 'Parameter.Value' \
  --output text)

echo "📥 Pulling Ansible playbooks..."
mkdir -p /opt/ansible-config
cd /opt/ansible-config
aws s3 sync s3://$ansible_bucket/ansible/ ./ansible/ --region "$aws_region"

# ============================================================================
# Run Ansible Playbook
# ============================================================================
echo "📝 Creating Ansible variables..."
mkdir -p /opt/ansible-config/ansible/group_vars
ECR_REGISTRY=$(echo ${docker_image_uri} | cut -d'/' -f1)

cat > /opt/ansible-config/ansible/group_vars/all.yml <<EOF
ansible_python_interpreter: /usr/bin/python3
aws_region: ${aws_region}
ecr_registry: $ECR_REGISTRY
docker_image_uri: ${docker_image_uri}
jwt_secret: $JWT_SECRET
efs_file_system_id: ${efs_file_system_id}
efs_dns_name: ${efs_dns_name}
vpc_cidr: 10.0.0.0/16
database_url: file:/mnt/efs/database/dev.db
EOF

echo "🎬 Running Ansible playbook..."
cd /opt/ansible-config/ansible
# Note: AL2023 uses /usr/bin/python3
ansible-playbook -i inventory/localhost.yml site.yml -v

echo "✅ EC2 instance configuration complete!"
echo "Timestamp: $(date)"
