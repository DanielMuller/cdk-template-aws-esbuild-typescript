#!/usr/bin/env bash
# bootstrap.sh — ensure CDK bootstrap stack exists in the target account/region
# Usage: ./scripts/bootstrap.sh <aws-account-id> <region>

set -euo pipefail

# ── helpers ───────────────────────────────────────────────────────────────────

usage() {
  echo "Usage: $0 <aws-account-id> <region>"
  echo "  e.g. $0 123456789012 eu-west-1"
  exit 1
}

# ── validate input ────────────────────────────────────────────────────────────

[[ $# -eq 2 ]] || usage
ACCOUNT="$1"
REGION="$2"

if ! [[ "$ACCOUNT" =~ ^[0-9]{12}$ ]]; then
  echo "Error: account ID must be a 12-digit number"
  exit 1
fi

# ── check AWS credentials ─────────────────────────────────────────────────────

echo "Checking AWS credentials..."
CALLER_ACCOUNT=$(aws sts get-caller-identity --query Account --output text 2>/dev/null || true)

if [[ -z "$CALLER_ACCOUNT" ]]; then
  echo "Error: no valid AWS credentials found. Configure AWS CLI credentials and try again."
  exit 1
fi

if [[ "$CALLER_ACCOUNT" != "$ACCOUNT" ]]; then
  echo "Error: current credentials belong to account $CALLER_ACCOUNT, expected $ACCOUNT"
  exit 1
fi

echo "  Authenticated as account $CALLER_ACCOUNT"

# ── check for existing bootstrap stack ───────────────────────────────────────

BOOTSTRAP_STACK="CDKToolkit"
echo "Checking for existing CDK bootstrap stack '$BOOTSTRAP_STACK' in $REGION..."

STACK_STATUS=$(aws cloudformation describe-stacks \
  --stack-name "$BOOTSTRAP_STACK" \
  --region "$REGION" \
  --query "Stacks[0].StackStatus" \
  --output text 2>/dev/null || echo "DOES_NOT_EXIST")

if [[ "$STACK_STATUS" == "DOES_NOT_EXIST" ]]; then
  echo "  Bootstrap stack not found. Running cdk bootstrap..."
  npx cdk bootstrap "aws://${ACCOUNT}/${REGION}"
  echo "  Bootstrap complete."
elif [[ "$STACK_STATUS" == "CREATE_COMPLETE" || "$STACK_STATUS" == "UPDATE_COMPLETE" ]]; then
  BOOTSTRAP_VERSION=$(aws cloudformation describe-stacks \
    --stack-name "$BOOTSTRAP_STACK" \
    --region "$REGION" \
    --query "Stacks[0].Parameters[?ParameterKey=='BootstrapVersion'].ParameterValue" \
    --output text 2>/dev/null || echo "unknown")
  echo "  Bootstrap stack already exists (status: $STACK_STATUS, version: $BOOTSTRAP_VERSION). Skipping."
else
  echo "  Bootstrap stack exists with status '$STACK_STATUS'."
  read -r -p "  Run cdk bootstrap anyway to update it? [y/N] " CONFIRM
  if [[ "$CONFIRM" =~ ^[Yy]$ ]]; then
    npx cdk bootstrap "aws://${ACCOUNT}/${REGION}"
    echo "  Bootstrap updated."
  else
    echo "  Skipped."
  fi
fi

echo ""
echo "Done. You can now deploy with: npx cdk deploy"
