#!/usr/bin/env bash
# init.sh — rename template identifiers and install dependencies
# Usage: ./scripts/init.sh <project-name>
#
# <project-name> must be in kebab-case, e.g. my-awesome-stack
# The script derives PascalCase and camelCase variants automatically.

set -euo pipefail

# ── helpers ──────────────────────────────────────────────────────────────────

usage() {
  echo "Usage: $0 <project-name>"
  echo "  <project-name>  kebab-case name, e.g. my-awesome-stack"
  exit 1
}

to_pascal() {
  # kebab-case -> PascalCase
  echo "$1" | sed -E 's/(^|-)([a-z])/\U\2/g'
}

to_camel() {
  # kebab-case -> camelCase
  local pascal
  pascal=$(to_pascal "$1")
  echo "${pascal,}"
}

# ── validate input ────────────────────────────────────────────────────────────

[[ $# -eq 1 ]] || usage
PROJECT_KEBAB="$1"

if ! [[ "$PROJECT_KEBAB" =~ ^[a-z][a-z0-9-]+$ ]]; then
  echo "Error: project name must be kebab-case (lowercase letters, digits, hyphens), e.g. my-stack"
  exit 1
fi

PROJECT_PASCAL=$(to_pascal "$PROJECT_KEBAB")
PROJECT_CAMEL=$(to_camel "$PROJECT_KEBAB")

TEMPLATE_KEBAB="cdk-template-aws-esbuild-typescript"
TEMPLATE_PASCAL="CdkTemplateAwsEsbuildTypescript"
TEMPLATE_CAMEL="cdkTemplateAwsEsbuildTypescript"

echo "Renaming template identifiers:"
echo "  kebab  : $TEMPLATE_KEBAB  →  $PROJECT_KEBAB"
echo "  PascalCase : $TEMPLATE_PASCAL  →  $PROJECT_PASCAL"
echo "  camelCase  : $TEMPLATE_CAMEL  →  $PROJECT_CAMEL"
echo ""

# ── rename source files ───────────────────────────────────────────────────────

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

rename_file() {
  local old="$1" new="$2"
  if [[ -f "$old" ]]; then
    mv "$old" "$new"
    echo "  renamed $old → $new"
  fi
}

rename_file \
  "$ROOT/bin/${TEMPLATE_CAMEL}.ts" \
  "$ROOT/bin/${PROJECT_CAMEL}.ts"

rename_file \
  "$ROOT/lib/${TEMPLATE_CAMEL}Stack.ts" \
  "$ROOT/lib/${PROJECT_CAMEL}Stack.ts"

rename_file \
  "$ROOT/test/${TEMPLATE_CAMEL}.test.ts" \
  "$ROOT/test/${PROJECT_CAMEL}.test.ts"

# ── rewrite file contents ─────────────────────────────────────────────────────

FILES=(
  "$ROOT/package.json"
  "$ROOT/cdk.json"
  "$ROOT/bin/${PROJECT_CAMEL}.ts"
  "$ROOT/lib/${PROJECT_CAMEL}Stack.ts"
  "$ROOT/test/${PROJECT_CAMEL}.test.ts"
)

for f in "${FILES[@]}"; do
  if [[ -f "$f" ]]; then
    sed -i \
      -e "s/${TEMPLATE_PASCAL}/${PROJECT_PASCAL}/g" \
      -e "s/${TEMPLATE_CAMEL}/${PROJECT_CAMEL}/g" \
      -e "s/${TEMPLATE_KEBAB}/${PROJECT_KEBAB}/g" \
      "$f"
    echo "  updated $f"
  fi
done

# ── update package.json metadata ─────────────────────────────────────────────

GITHUB_USER=""
if command -v gh &>/dev/null; then
  GITHUB_USER=$(gh api user --jq '.login' 2>/dev/null || true)
fi

if [[ -n "$GITHUB_USER" ]]; then
  REPO_URL="https://github.com/${GITHUB_USER}/${PROJECT_KEBAB}"
  sed -i \
    -e "s|\"homepage\": \".*\"|\"homepage\": \"${REPO_URL}\"|" \
    -e "s|\"url\": \"https://github.com/.*/issues\"|\"url\": \"${REPO_URL}/issues\"|" \
    -e "s|\"url\": \"git+https://github.com/.*.git\"|\"url\": \"git+${REPO_URL}.git\"|" \
    "$ROOT/package.json"
  echo "  updated repository URLs for github.com/${GITHUB_USER}"
fi

sed -i \
  -e "s|\"description\": \".*\"|\"description\": \"\"|" \
  -e "s|\"author\": \".*\"|\"author\": \"\"|" \
  "$ROOT/package.json"

# ── install ───────────────────────────────────────────────────────────────────

echo ""
echo "Installing dependencies..."
cd "$ROOT"
npm install

echo ""
echo "Done. Next steps:"
echo "  1. Fill in 'description' and 'author' in package.json"
echo "  2. Run: ./scripts/bootstrap.sh <aws-account-id> <region>"
echo "  3. Start building in lib/${PROJECT_CAMEL}Stack.ts"
