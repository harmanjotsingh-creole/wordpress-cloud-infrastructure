# WordPress Application - Production Infrastructure

**Continuous Delivery System with Multi-Tier Architecture on AWS**

---

## Executive Summary

This repository contains a complete production-ready infrastructure implementation for the WordPress Application, deployed on AWS using Infrastructure as Code (Terraform) and Configuration Management (Ansible). The system implements a scalable, highly available, multi-tier architecture with automated deployment, comprehensive monitoring, and automated backups.

### Key Features

- ✅ **Multi-Tier Architecture**: Application and database tiers with proper separation
- ✅ **Infrastructure as Code**: 100% Terraform-managed infrastructure
- ✅ **Configuration Management**: Masterless Ansible via S3
- ✅ **Automated CI/CD**: GitHub Actions pipeline with zero-downtime deployments
- ✅ **Automated Backups**: Daily SQLite backups to S3 with 7-day retention
- ✅ **Centralized Logging**: CloudWatch Logs with off-host aggregation
- ✅ **Historical Metrics**: CloudWatch Dashboard for performance monitoring
- ✅ **Horizontal Scaling**: Auto Scaling Groups with CloudWatch alarms
- ✅ **High Availability**: Multi-AZ deployment with read/write split
- ✅ **Runtime Management**: Scripts for start/stop/scale operations

---

## Architecture Overview

### Architecture Tiers

#### **1. Application Tier** (Private Subnets)
- **Reader Auto Scaling Group**: 2-5 EC2 instances (t3.small)
  - Handles all GET requests
  - Auto-scales based on CPU utilization
  - Deployed across 2 Availability Zones
- **Writer Auto Scaling Group**: 1 EC2 instance (t3.small)
  - Handles all POST/PUT/DELETE requests
  - Ensures SQLite write consistency
  - Single instance for atomic writes

#### **2. Load Balancing Tier** (Public Subnets)
- **Application Load Balancer**
  - Method-based routing (GET → Readers, POST/PUT/DELETE → Writer)
  - Health checks via `/` endpoint
  - Cross-zone load balancing enabled

#### **3. Database Tier** (Private Subnets)
- **Elastic File System (EFS)**
  - SQLite database storage shared across instances
  - Multi-AZ mount targets for high availability
  - Encrypted at rest with AWS managed keys
  - General Purpose performance mode with Bursting throughput

#### **4. Monitoring & Logging Tier**
- **CloudWatch Logs**: System, Docker, user-data, and backup logs
- **CloudWatch Dashboard**: Real-time metrics and historical data
- **CloudWatch Alarms**: Auto-scaling triggers and health alerts

#### **5. Networking Tier**
- **VPC**: Isolated network with CIDR 10.0.0.0/16
- **Public Subnets**: ALB deployment across 2 AZs
- **Private Subnets**: Application instances and EFS
- **NAT Gateways**: Outbound internet access for private subnets
- **VPC Endpoints**: SSM Session Manager for secure access

#### **6. Security Tier**
- **IAM Roles**: Instance profiles with least privilege access
- **Security Groups**: Network isolation between tiers
- **AWS Systems Manager Parameter Store**: Secrets management (JWT_SECRET)
- **Encryption**: EFS and EBS volumes encrypted at rest

---

## Architecture Diagrams

### Simplified Architecture (ASCII)

```
┌─────────────────────────────────────────────────────────────────┐
│                        Internet                                  │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             ▼
                    ┌────────────────┐
                    │  Application   │
                    │ Load Balancer  │
                    │   (Public)     │
                    └───┬────────┬───┘
                        │        │
        GET requests    │        │    POST/PUT/DELETE
                        │        │
            ┌───────────▼──┐  ┌──▼───────────┐
            │   Reader     │  │   Writer     │
            │     ASG      │  │     ASG      │
            │  (2-5 inst)  │  │  (1 inst)    │
            │   Private    │  │   Private    │
            └──────┬───────┘  └──────┬───────┘
                   │                 │
                   └────────┬────────┘
                            │
                            ▼
                   ┌────────────────┐
                   │      EFS       │
                   │  (SQLite DB)   │
                   │  Multi-AZ      │
                   └────────────────┘
                            │
                            ▼
                   ┌────────────────┐
                   │   S3 Buckets   │
                   │ - Backups      │
                   │ - Ansible      │
                   │ - TF State     │
                   └────────────────┘

Monitoring: CloudWatch (Logs, Metrics, Alarms, Dashboard)
Security: IAM Roles, Security Groups, Parameter Store
```

---

## Technology Stack

### Infrastructure & Orchestration
- **Cloud Provider**: Amazon Web Services (AWS)
- **Infrastructure as Code**: Terraform 1.6.0+
- **Configuration Management**: Ansible (Masterless via S3)
- **CI/CD**: GitHub Actions
- **Container Runtime**: Docker
- **Process Manager**: Single process per container (native Node.js)

### Application Stack
- **Framework**: WordPress (PHP)
- **Language**: TypeScript
- **Database**: SQLite with Prisma ORM
- **Authentication**: JWT (JSON Web Tokens)

### AWS Services Used
- **Compute**: EC2 (Auto Scaling Groups), Application Load Balancer
- **Storage**: EFS (Elastic File System), S3, EBS
- **Networking**: VPC, NAT Gateway, Internet Gateway, VPC Endpoints
- **Security**: IAM, Security Groups, Parameter Store
- **Monitoring**: CloudWatch (Logs, Metrics, Alarms, Dashboard)
- **Container Registry**: ECR (Elastic Container Registry)
- **Management**: Systems Manager (Session Manager)

---

## Features & Compliance

### ✅ Architecture Requirements

| Requirement | Implementation | Status |
|------------|----------------|--------|
| Multi-tier architecture | Application, Database, Networking, Monitoring tiers | ✅ Complete |
| Provisioned via Ansible | Masterless Ansible playbooks deployed via S3 | ✅ Complete |
| Automated deployment | GitHub Actions CI/CD pipeline | ✅ Complete |
| Automated testing | Health checks at multiple levels (Docker, ALB, CI/CD) | ✅ Complete |
| Daily backups | Automated daily backups to S3 (2 AM daily, 7-day retention) | ✅ Complete |
| Off-host logging | CloudWatch Logs with log groups for all tiers | ✅ Complete |
| Cloud deployment | AWS (Multi-AZ, Multi-tier) | ✅ Complete |
| Historical metrics | CloudWatch Dashboard with ALB, EC2, ASG metrics | ✅ Complete |

### ✅ Bonus Features

- **Performance Monitoring**: CloudWatch alarms for CPU, response time, target health
- **Zero-Downtime Deployments**: Rolling updates with health checks
- **Read/Write Split**: Optimized routing for SQLite concurrency
- **Infrastructure Idempotency**: Bootstrap scripts support multi-account deployments
- **Atomic Backups**: SQLite `.backup` command for consistency
- **Graceful Shutdown**: ALB connection draining + Docker stop timeout

---

## Repository Structure

### Deliverables (Final Submission)

```
.
├── .github/                    # CI/CD Pipeline
│   └── workflows/
│       └── deploy-aws.yml      # Complete automated deployment pipeline
│
├── ansible/                    # Configuration Management
│   ├── site.yml               # Main playbook
│   ├── inventory/             # Inventory files
│   │   └── localhost.yml
│   └── roles/                 # Ansible roles
│       ├── docker/            # Docker installation
│       ├── cloudwatch/        # CloudWatch Agent setup
│       ├── efs/              # EFS mounting
│       ├── security/         # Security hardening
│       └── application/      # Application deployment
│
├── infrastructure/            # Infrastructure as Code (Terraform)
│   ├── main.tf               # Main infrastructure definition
│   ├── secrets.tf            # Secrets management (Parameter Store)
│   ├── imports.tf            # Data sources
│   ├── cleanup/              # Cleanup module (optional)
│   └── modules/
│       ├── vpc/              # VPC and networking
│       ├── security-groups/  # Security group definitions
│       ├── vpc-endpoints/    # VPC endpoints for SSM
│       ├── alb/              # Application Load Balancer
│       ├── efs/              # Elastic File System
│       ├── iam/              # IAM roles and policies
│       ├── launch-template/  # EC2 launch templates + user-data
│       ├── asg/              # Auto Scaling Groups
│       └── cloudwatch/       # CloudWatch logs, dashboard, alarms
│
├── scripts/                   # Operational Scripts
│   ├── control.sh            # Runtime management (start/stop/scale)
│   ├── backup-efs.sh         # Database backup script
│   ├── restore.sh            # Database restore script
│   ├── verify-infrastructure.sh  # Infrastructure validation
│   ├── test-docker-build.sh  # Local Docker build testing
│   ├── performance-test.sh   # Performance benchmarking (k6)
│   └── README.md             # Scripts documentation
│
├── Dockerfile                 # Multi-stage Docker build for Nitro app
├── README.md                  # This file (project documentation)
├── IMPLEMENTATION_REVIEW.md   # Technical implementation review
└── FIXES_APPLIED.md          # Applied fixes documentation
```

### Application Code (Not Modified)
```
realworld/                     # Original WordPress application
├── apps/api/                 # Nitro API (unchanged)
└── api/                      # API tests and OpenAPI spec
```

**Note**: Application code in `realworld/` was not modified per project requirements.

---

## Deployment Guide

### Prerequisites

1. **AWS Account** with appropriate permissions
2. **GitHub Repository** with the following secrets configured:
   - `AWS_ACCESS_KEY_ID`
   - `AWS_SECRET_ACCESS_KEY`
3. **Local Tools** (for manual deployment):
   - Terraform 1.6.0+
   - AWS CLI v2
   - Docker

### Automated Deployment (Recommended)

The entire infrastructure is deployed automatically via GitHub Actions on push to `main` or `master` branch.

#### Deployment Pipeline Stages:

1. **Bootstrap** (Idempotent)
   - Creates S3 buckets (Terraform state, Ansible playbooks, Backups)
   - Uses AWS Account ID for unique bucket naming
   - Uploads Ansible playbooks to S3

2. **Build & Push**
   - Builds Docker image (multi-stage build)
   - Tags with Git commit SHA
   - Pushes to Amazon ECR

3. **Infrastructure Deployment**
   - Terraform plan and apply
   - Creates all AWS resources
   - Configures read/write split ALB routing

4. **Health Check**
   - Waits for instance initialization
   - Validates ALB health endpoint
   - Confirms application availability

#### Triggering Deployment:

```bash
# Push to main branch triggers automatic deployment
git push origin main
```

#### Monitoring Deployment:

- Navigate to **GitHub Actions** tab in repository
- View real-time deployment logs
- Pipeline outputs ALB DNS name upon success

### Manual Deployment (Optional)

For manual deployment or testing:

```bash
# 1. Bootstrap Terraform state (one-time)
./scripts/bootstrap-state.sh  # If needed

# 2. Build and push Docker image
cd infrastructure
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
./scripts/build-and-push.sh

# 3. Deploy infrastructure
cd infrastructure
terraform init \
  -backend-config="bucket=wordpress-demo-state-${ACCOUNT_ID}" \
  -backend-config="key=terraform.tfstate" \
  -backend-config="region=us-east-1"

terraform plan
terraform apply

# 4. Get ALB DNS
terraform output alb_dns_name
```

---

## Runtime Management

### Starting/Stopping Application

```bash
# Start all instances (Reader + Writer)
./scripts/control.sh start

# Stop all instances
./scripts/control.sh stop

# Start only Reader instances
./scripts/control.sh start reader

# Start only Writer instance
./scripts/control.sh start writer
```

### Scaling Operations

```bash
# Check current status
./scripts/control.sh status

# Scale Reader ASG to 3 instances
./scripts/control.sh scale 3 reader

# Scale Reader ASG to 5 instances (max)
./scripts/control.sh scale 5 reader

# Note: Writer ASG is fixed at 1 instance (SQLite write consistency)
```

### Backup Operations

#### Automated Daily Backups
- **Schedule**: Daily at 2:00 AM UTC (cron job on Writer instance)
- **Location**: S3 bucket `wordpress-demo-backups-{ACCOUNT_ID}`
- **Retention**: 7 days (automatically deleted after)
- **Method**: SQLite `.backup` command (atomic, consistent)

#### Manual Backup
```bash
# Trigger backup manually (via SSM)
WRITER_INSTANCE=$(aws ec2 describe-instances \
  --filters "Name=tag:Role,Values=writer" "Name=instance-state-name,Values=running" \
  --query "Reservations[0].Instances[0].InstanceId" --output text)

aws ssm send-command \
  --document-name "AWS-RunShellScript" \
  --targets "Key=instanceids,Values=${WRITER_INSTANCE}" \
  --parameters 'commands=["/usr/local/bin/backup-efs.sh"]'
```

#### Restore from Backup
```bash
# Restore latest backup (via SSM)
aws ssm send-command \
  --document-name "AWS-RunShellScript" \
  --targets "Key=instanceids,Values=${WRITER_INSTANCE}" \
  --parameters 'commands=["/usr/local/bin/restore.sh"]'
```

---

## Monitoring & Logging

### CloudWatch Dashboard

Access the CloudWatch Dashboard for real-time metrics:

```bash
# Get dashboard URL
cd infrastructure
terraform output cloudwatch_dashboard_url
```

**Dashboard Metrics**:
- ALB: Response time, request count, 2XX/4XX/5XX responses
- EC2: CPU utilization, network in/out
- ASG: Desired capacity, in-service instances, total instances
- Recent logs from all tiers

### Accessing Logs

#### Via AWS Console
1. Navigate to **CloudWatch → Log Groups**
2. Available log groups:
   - `/aws/ec2/wordpress-demo-api/system` - System logs
   - `/aws/ec2/wordpress-demo-api/docker` - Docker container logs
   - `/aws/ec2/wordpress-demo-api/user-data` - Instance initialization logs
   - `/aws/ec2/wordpress-demo-api/backups` - Backup operation logs

#### Via AWS CLI
```bash
# Tail system logs (live)
aws logs tail /aws/ec2/wordpress-demo-api/system --follow

# Tail Docker logs (live)
aws logs tail /aws/ec2/wordpress-demo-api/docker --follow

# Query logs (last 1 hour)
aws logs filter-log-events \
  --log-group-name /aws/ec2/wordpress-demo-api/system \
  --start-time $(date -u -d '1 hour ago' +%s)000
```

### Instance Access (Troubleshooting)

**Secure access via AWS Systems Manager Session Manager** (no SSH keys required):

```bash
# List running instances
aws ec2 describe-instances \
  --filters "Name=tag:ManagedBy,Values=terraform" "Name=instance-state-name,Values=running" \
  --query 'Reservations[*].Instances[*].[InstanceId,Tags[?Key==`Role`].Value|[0]]' \
  --output table

# Connect to instance
aws ssm start-session --target <instance-id>
```

---

## Validation & Testing

### Infrastructure Validation

```bash
# Validate all infrastructure resources
./scripts/verify-infrastructure.sh
```

**Checks**:
- ✅ VPC and subnets
- ✅ Application Load Balancer and target groups
- ✅ EFS file system and mount targets
- ✅ Auto Scaling Groups (Reader + Writer)
- ✅ EC2 instances
- ✅ Security Groups
- ✅ Parameter Store (JWT_SECRET)
- ✅ CloudWatch log groups and dashboard
- ✅ IAM roles and instance profiles
- ✅ S3 buckets

### Application Health Check

```bash
# Get ALB DNS
ALB_DNS=$(cd infrastructure && terraform output -raw alb_dns_name)

# Test health endpoint
curl http://${ALB_DNS}/

# Test API endpoints
curl http://${ALB_DNS}/api/articles
curl http://${ALB_DNS}/api/profiles/demo

# Test write endpoint (should route to Writer)
curl -X POST http://${ALB_DNS}/api/users \
  -H "Content-Type: application/json" \
  -d '{"user":{"email":"test@example.com","username":"testuser","password":"password123"}}'
```

### Performance Testing

```bash
# Run k6 performance tests
./scripts/performance-test.sh <ALB_DNS>

# Custom k6 test
k6 run --vus 10 --duration 30s performance-test.js
```

---

## Configuration

### Terraform Variables

Key variables (can be overridden):

| Variable | Default | Description |
|----------|---------|-------------|
| `aws_region` | `us-east-1` | AWS region for deployment |
| `instance_type` | `t3.small` | EC2 instance type |
| `docker_image_uri` | (required) | ECR image URI |
| `docker_image_tag` | (required) | Docker image tag |
| `ansible_s3_bucket` | (auto) | S3 bucket for Ansible playbooks |
| `backups_s3_bucket` | (auto) | S3 bucket for backups |
| `jwt_secret` | (generated) | JWT secret (auto-generated if not provided) |

### Environment Variables

Application environment variables (set via Ansible):

| Variable | Description | Source |
|----------|-------------|--------|
| `JWT_SECRET` | JWT signing secret | AWS Parameter Store |
| `DATABASE_URL` | Prisma database URL | Ansible (file path) |
| `PORT` | Application port | Fixed (3000) |
| `NODE_ENV` | Node environment | Fixed (production) |

---

## Architecture Decisions

### Read/Write Split Strategy

**Problem**: SQLite has limited write concurrency
**Solution**: Separate reader and writer instances with ALB routing

**Benefits**:
- ✅ Read scalability (2-5 reader instances)
- ✅ Write consistency (single writer instance)
- ✅ No code changes required
- ✅ Optimal for read-heavy workloads

**Implementation**:
- ALB routes GET requests → Reader ASG
- ALB routes POST/PUT/DELETE → Writer ASG
- Both ASGs share EFS-mounted SQLite database

### Database Storage: EFS vs. RDS

**Decision**: EFS with SQLite (keep existing database)
**Rationale**:
- ✅ No code changes required (project constraint)
- ✅ Prisma schema uses SQLite (provider hardcoded)
- ✅ Multi-AZ availability via EFS
- ✅ Simple backup strategy (SQLite `.backup` command)

**Trade-offs**:
- Limited write concurrency (mitigated by writer ASG)
- Performance vs. managed RDS (acceptable for demo)

### Configuration Management: Ansible via S3

**Decision**: Masterless Ansible stored in S3
**Rationale**:
- ✅ No persistent Ansible control node required
- ✅ Serverless approach (cost-effective)
- ✅ User-data script downloads and executes
- ✅ Versioned playbooks in S3

**Alternative Considered**: AWS Systems Manager State Manager
**Reason for Ansible**: Project requirement explicitly mentions Ansible

### Instance Access: SSM vs. SSH

**Decision**: AWS Systems Manager Session Manager
**Rationale**:
- ✅ No SSH keys to manage
- ✅ No bastion host required
- ✅ Audit logging via CloudTrail
- ✅ Private subnet access without NAT

---

## Security Features

### Network Security
- Private subnets for application and database tiers
- Security groups with least privilege access
- NAT Gateways for outbound internet (no inbound)
- VPC endpoints for AWS service access

### Data Security
- EFS encrypted at rest (AWS managed keys)
- EBS volumes encrypted at rest
- Secrets stored in Parameter Store (SecureString)
- S3 bucket encryption enabled
- TLS/IAM authentication for EFS mounts

### Access Control
- IAM roles for EC2 instances (no access keys)
- Instance profiles with minimal permissions
- SSM Session Manager for secure access
- No SSH keys required or exposed

### Application Security
- JWT-based authentication
- Environment variable injection (no hardcoded secrets)
- Docker container isolation
- Security hardening via Ansible

---

## Cost Optimization

### Estimated Monthly Costs (us-east-1)

| Service | Configuration | Est. Monthly Cost |
|---------|--------------|-------------------|
| EC2 Instances | 3x t3.small (2 readers + 1 writer) | ~$45 |
| Application Load Balancer | 1 ALB | ~$22 |
| NAT Gateway | 1 NAT Gateway (single AZ) | ~$32 |
| EFS | 10 GB storage (bursting) | ~$3 |
| S3 | Backups + state (~50 GB) | ~$1 |
| CloudWatch | Logs + metrics | ~$5 |
| Data Transfer | Moderate usage | ~$10 |
| **Total** | | **~$118/month** |

**Cost Optimization Strategies**:
- Use Spot Instances for Reader ASG (up to 70% savings)
- Schedule instances (stop during off-hours)
- Use S3 Intelligent-Tiering for backups
- Adjust log retention policies

### Scaling for Production

To scale for production workloads:

1. **Horizontal Scaling**: Increase Reader ASG max size (5 → 10+)
2. **Vertical Scaling**: Use larger instance types (t3.medium, c5.large)
3. **Multi-Region**: Deploy in multiple AWS regions
4. **CDN**: Add CloudFront for static assets
5. **Database Migration**: Consider PostgreSQL/RDS for better write performance

---

## Troubleshooting

### Common Issues

#### 1. Health Check Failures
```bash
# Check target group health
aws elbv2 describe-target-health \
  --target-group-arn <TARGET_GROUP_ARN>

# Check instance logs
aws logs tail /aws/ec2/wordpress-demo-api/docker --follow

# Check user-data execution
aws logs tail /aws/ec2/wordpress-demo-api/user-data --follow
```

#### 2. Instance Not Launching
```bash
# Check Auto Scaling Group activity
aws autoscaling describe-scaling-activities \
  --auto-scaling-group-name wordpress-demo-reader-asg

# Check Launch Template
aws ec2 describe-launch-template-versions \
  --launch-template-id <TEMPLATE_ID>
```

#### 3. Database Connection Issues
```bash
# Connect to instance via SSM
aws ssm start-session --target <INSTANCE_ID>

# Check EFS mount
mount | grep efs
ls -la /mnt/efs/database/

# Check database file
ls -la /mnt/efs/database/dev.db

# Test Docker container
docker exec wordpress-demo-api ls -la /app/prisma/data/
```

#### 4. Backup Failures
```bash
# Check backup logs
aws logs tail /aws/ec2/wordpress-demo-api/backups --follow

# List S3 backups
aws s3 ls s3://wordpress-demo-backups-${ACCOUNT_ID}/backups/

# Manually trigger backup
/usr/local/bin/backup-efs.sh
```

---

## Maintenance

### Regular Maintenance Tasks

| Task | Frequency | Command |
|------|-----------|---------|
| Security updates | Weekly | Handled by Ansible security role |
| Backup verification | Weekly | `aws s3 ls s3://wordpress-demo-backups-{ACCOUNT_ID}/backups/` |
| Log review | Daily | Check CloudWatch Dashboard |
| Cost review | Monthly | AWS Cost Explorer |
| Performance review | Weekly | CloudWatch metrics + k6 tests |

### Updating Application Code

```bash
# 1. Commit application changes to realworld/
git add Docker build context
git commit -m "Update application code"

# 2. Push to trigger CI/CD
git push origin main

# 3. Monitor deployment in GitHub Actions
# 4. Verify deployment
curl http://${ALB_DNS}/
```

### Infrastructure Updates

```bash
# 1. Modify Terraform configuration
cd infrastructure
# Edit .tf files

# 2. Plan changes
terraform plan

# 3. Apply changes
terraform apply

# 4. Verify infrastructure
./scripts/verify-infrastructure.sh
```

---

## Cleanup / Teardown

### Destroy Infrastructure

**⚠️ WARNING**: This will delete all resources except S3 buckets (backups, state, Ansible)

```bash
cd infrastructure

# Destroy all resources
terraform destroy -auto-approve

# Clean up ECR images
aws ecr delete-repository --repository-name wordpress-demo-api --force

# Optional: Delete S3 buckets (⚠️ includes backups and Terraform state)
aws s3 rb s3://wordpress-demo-state-${ACCOUNT_ID} --force
aws s3 rb s3://wordpress-demo-ansible-${ACCOUNT_ID} --force
aws s3 rb s3://wordpress-demo-backups-${ACCOUNT_ID} --force
```

---

## Support & Documentation

### Additional Documentation

- **`IMPLEMENTATION_REVIEW.md`**: Technical implementation review and validation
- **`FIXES_APPLIED.md`**: Applied fixes and improvements
- **`scripts/README.md`**: Operational scripts documentation
- **`infrastructure/cleanup/README.md`**: Infrastructure cleanup procedures

### Project Links

- **Application**: [WordPress API](https://github.com/gothinkster/realworld)
- **API Specification**: [WordPress API Spec](https://realworld-docs.netlify.app/docs/specs/backend-specs/endpoints)
- **Architecture Reference**: See `IMPLEMENTATION_REVIEW.md`

### Getting Help

1. **Infrastructure Issues**: Check `./scripts/verify-infrastructure.sh` output
2. **Application Issues**: Check CloudWatch logs (`/aws/ec2/wordpress-demo-api/*`)
3. **Deployment Issues**: Review GitHub Actions workflow logs
4. **AWS Issues**: Use AWS Support or check AWS Service Health Dashboard

---

## Deliverables Checklist

### ✅ Required Deliverables

- [x] **Architectural Diagram** - See "Architecture Overview" section above
- [x] **Configuration Scripts**
  - [x] Terraform modules (`infrastructure/`)
  - [x] Ansible playbooks (`ansible/`)
- [x] **Runtime Handling Scripts**
  - [x] Start/stop/scale (`scripts/control.sh`)
- [x] **Backup Scripts**
  - [x] Backup (`scripts/backup-efs.sh`)
  - [x] Restore (`scripts/restore.sh`)
- [x] **CI/CD Pipeline** (`.github/workflows/deploy-aws.yml`)
- [x] **Multi-Tier Architecture** - Application, Database, Networking tiers
- [x] **Automated Provisioning** - 100% Ansible-managed configuration
- [x] **Automated Deployment** - Complete GitHub Actions pipeline
- [x] **Daily Backups** - Automated with 7-day retention
- [x] **Centralized Logging** - CloudWatch Logs (off-host)
- [x] **Historical Metrics** - CloudWatch Dashboard

### ✅ Bonus Features

- [x] **Performance Regression Detection** - CloudWatch alarms + k6 tests
- [x] **Zero-Downtime Deployments** - Rolling updates with health checks
- [x] **Multi-Account Support** - Account ID-based resource naming
- [x] **Infrastructure Idempotency** - Bootstrap scripts support redeployment

---

## License

This infrastructure implementation is provided as-is for evaluation purposes.

The WordPress application is licensed under MIT License. See `realworld/` directory for application license.

---

## Authors

Infrastructure & DevOps Implementation - 2026

**Technologies Used**: AWS, Terraform, Ansible, GitHub Actions, Docker, Nitro, Prisma, SQLite

---

**Status**: ✅ Production Ready | **Last Updated**: January 2026
