# Helper Scripts

These are **optional local development helper scripts** - they are NOT part of the CI/CD pipeline.

## Available Scripts

### 🔍 verify-infrastructure.sh

**Purpose:** Verify that Terraform created all AWS resources correctly.

**Usage:**
```bash
./scripts/verify-infrastructure.sh
```

**What it checks:**
- VPC, subnets, IGW, NAT Gateways
- Application Load Balancer
- Target Groups
- EFS File System
- Auto Scaling Groups
- EC2 Instances
- Security Groups
- Parameter Store (JWT_SECRET)
- CloudWatch Log Groups & Dashboard
- IAM Roles & Instance Profiles
- S3 Buckets

**When to use:**
- After `terraform apply` to verify everything was created
- When debugging infrastructure issues
- To get a quick overview of deployed resources

---

### 🐳 test-docker-build.sh

**Purpose:** Test Docker build locally before pushing to ECR.

**Usage:**
```bash
./scripts/test-docker-build.sh
```

**What it does:**
- Checks if Docker is available
- Verifies Dockerfile and source code exist
- Builds Docker image locally
- Verifies image structure (`.output`, Prisma client, etc.)
- Tests container startup
- Shows container logs

**When to use:**
- Before enabling Docker build in CI/CD
- When debugging Docker build issues
- To test changes to Dockerfile locally
- Before committing Dockerfile changes

---

## Not Included (Pure Terraform/IaC Solutions)

### ❌ cleanup-eips.sh (DELETED)

**Replaced by:** `infrastructure/cleanup/main.tf` (pure Terraform)

**Why removed:** We now use pure Infrastructure as Code (Terraform) instead of bash scripts.

**New approach:**
```bash
cd infrastructure/cleanup
terraform init && terraform plan
terraform apply
```

See `infrastructure/cleanup/README.md` for details.

---

## CI/CD Pipeline

**Important:** These scripts are NOT used in GitHub Actions. The CI/CD pipeline uses:
- ✅ Pure Terraform commands
- ✅ `terraform import` for existing resources
- ✅ Terraform lifecycle rules for idempotency
- ✅ Terraform cleanup module (not bash)

No bash loops or custom logic in the CI/CD pipeline - it's 100% Infrastructure as Code.

---

## Application Scripts

Application-specific scripts (like `realworld/api/run-api-tests.sh`) are separate and remain unchanged.
