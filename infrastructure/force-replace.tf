# Force Replace Configuration
# This file enables aggressive self-healing by allowing Terraform to destroy and recreate resources on conflicts

# Terraform will:
# 1. Try to import existing resources (via GitHub Actions import step)
# 2. If import fails or resources conflict, destroy and recreate them
# 3. No manual intervention required

# This approach is suitable for:
# - Development/sandbox environments
# - CI/CD where idempotency is critical
# - Situations where you want "self-healing" infrastructure

# Note: All resources have lifecycle rules that allow destruction and recreation
# See individual modules for specific lifecycle configurations
