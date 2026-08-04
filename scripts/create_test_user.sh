#!/bin/bash
# =============================================================================
# create_test_user.sh
# Creates a Cognito test user for local development.
#
# Usage:
#   ./scripts/create_test_user.sh <email> <temp-password>
#   ./scripts/create_test_user.sh student@aut.ac.nz TempPass123!
# =============================================================================

set -euo pipefail

EMAIL="${1:-student@aut.ac.nz}"
TEMP_PASSWORD="${2:-TempPass123!}"

echo "Reading Terraform outputs..."
USER_POOL_ID=$(terraform -chdir=terraform output -raw cognito_user_pool_id)

echo "Creating user: $EMAIL in pool: $USER_POOL_ID"

aws cognito-idp admin-create-user \
  --user-pool-id "$USER_POOL_ID" \
  --username "$EMAIL" \
  --temporary-password "$TEMP_PASSWORD" \
  --user-attributes Name=email,Value="$EMAIL" Name=email_verified,Value=true \
  --message-action SUPPRESS

aws cognito-idp admin-add-user-to-group \
  --user-pool-id "$USER_POOL_ID" \
  --username "$EMAIL" \
  --group-name "CafeManagers"

echo "✅ User created: $EMAIL"
echo "   Temporary password: $TEMP_PASSWORD"
echo "   The user must change their password on first login."
