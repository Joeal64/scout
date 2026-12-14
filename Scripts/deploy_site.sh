#!/bin/bash
# Publishes docs/ to Cloudflare Pages at https://<project>.pages.dev (free).
# First time only: make a free Cloudflare account, then run `npx wrangler login`.
# Usage: Scripts/deploy_site.sh [project-name]   (default: usescout)
set -euo pipefail
cd "$(dirname "$0")/.."
project="${1:-usescout}"

if ! npx --yes wrangler whoami 2>/dev/null | grep -qi "associated with the email\|You are logged in"; then
  echo "Not signed in to Cloudflare. Run: npx wrangler login" >&2; exit 1
fi
# Create the project the first time (ignored if it already exists).
npx --yes wrangler pages project create "$project" --production-branch main >/dev/null 2>&1 || true
npx --yes wrangler pages deploy docs --project-name "$project" --branch main --commit-dirty=true
echo "Live at https://$project.pages.dev"
