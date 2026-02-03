# Terraform Cleanup Configuration

## Purpose

This is a **pure Terraform/IaC solution** for cleaning up duplicate or orphaned resources from failed deployments. Run this **once** if you encounter "resource already exists" or "limit exceeded" errors.

**Replaces:** The bash script `scripts/cleanup-eips.sh` (now deleted) - this is the pure IaC approach.

## When to Use

Run this cleanup if you have:
- ❌ Duplicate Elastic IPs from failed Terraform runs
- ❌ "AddressLimitExceeded" errors
- ❌ Orphaned resources not tracked in Terraform state

## How It Works

1. **Detection**: Scans for all WordPress Demo EIPs using tags
2. **Analysis**: Identifies which EIPs are in use vs orphaned
3. **Cleanup**: Releases only unassociated (orphaned) EIPs
4. **Safe**: Will NOT release EIPs that are attached to NAT Gateways

## Usage

### Step 1: Check What Will Be Cleaned

```bash
cd infrastructure/cleanup
terraform init
terraform plan
```

**Review the output:**
- `cleanup_summary`: Shows total, in-use, and orphaned EIPs
- `cleanup_instructions`: Lists exact AWS commands

### Step 2: Run Cleanup (if needed)

```bash
# Apply cleanup
terraform apply -auto-approve

# Or target just the cleanup resource
terraform apply -target=null_resource.cleanup_eips -auto-approve
```

### Step 3: Verify Cleanup

```bash
# Check remaining EIPs
aws ec2 describe-addresses --region us-east-1

# Should show ≤5 EIPs total, ≤2 WordPress Demo EIPs
```

### Step 4: Return to Main Infrastructure

```bash
cd ../
terraform plan
terraform apply
```

## Example Output

```
cleanup_summary = {
  total_eips       = 7
  in_use_eips      = 2
  orphaned_eips    = 5
  orphaned_eip_ids = [
    "eipalloc-abc123",
    "eipalloc-def456",
    ...
  ]
  eips_by_name = {
    "realworld-nat-eip-1" = 3
    "realworld-nat-eip-2" = 2
  }
}

cleanup_instructions = <<EOT
Found 5 orphaned EIP(s) to clean up:
    
    aws ec2 release-address --allocation-id eipalloc-abc123
    aws ec2 release-address --allocation-id eipalloc-def456
    ...
    
Or run: terraform apply -target=null_resource.cleanup_eips -auto-approve
EOT
```

## Safety Features

✅ **Read-only by default**: `terraform plan` shows what would be cleaned  
✅ **Only orphaned resources**: Won't touch EIPs in use  
✅ **Separate state**: Independent from main infrastructure  
✅ **Idempotent**: Safe to run multiple times  
✅ **No destroy main resources**: Only cleans up orphans  

## Alternative: Manual Cleanup

If you prefer not to use Terraform for cleanup:

```bash
# List all EIPs
aws ec2 describe-addresses --region us-east-1

# Release specific orphaned EIP
aws ec2 release-address --allocation-id eipalloc-XXXXX
```

## Integration with Main Infrastructure

After cleanup, the main infrastructure (`infrastructure/main.tf`) will:
1. Use data sources to find existing EIPs
2. Reuse them if found (≥2 exist)
3. Create new ones only if needed (<2 exist)
4. Stay within AWS EIP limits

This is **pure Infrastructure as Code** - no bash scripts in CI/CD!
