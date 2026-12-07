#!/usr/bin/env bash
# Create a short-lived API token with one scope for one workspace, read it, and revoke it with the ibee CLI.
set -euo pipefail

# A new token gets at most the calling token's scopes, workspaces and expiry.
ibee --json api-tokens scopes | jq -r '.items[] | select(.scope == "vm.read") | "vm.read: \(.description)"'
ibee --json api-tokens list | jq -r '.items[:5][] | "\(.name): \(.status), \(.token_prefix)…, expires \(.expires_at)"'

EXPIRES=$(date -u -d '+1 day' +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -v+1d +%Y-%m-%dT%H:%M:%SZ)
CREATED=$(ibee --json api-tokens create --name example-read-only \
  --description "IBEE examples: read VMs for one day" \
  --scopes vm.read --workspace-ids "$IBEE_WORKSPACE_ID" --expires-at "$EXPIRES")
# .token holds the value, and only this answer has it: store it in your secret store now.
# Never print it, log it or commit it. The prefix is enough to recognise it later.
jq -r '"Created \(.name) (\(.token_prefix)…) with \(.scopes | join(", ")), expires \(.expires_at)"' <<<"$CREATED"
TOKEN_ID=$(jq -r .id <<<"$CREATED")
unset CREATED

ibee --json api-tokens get "$TOKEN_ID" | jq -r '"Read back: \(.status)"'

# A revoked token stops working on its next call and stays listed as revoked.
ibee --json api-tokens delete "$TOKEN_ID" --yes | jq -r '"\(.id): \(.status) at \(.revoked_at)"'
