#!/usr/bin/env bash
# Create a registry and a push token for Docker, list its repositories, then revoke the token and delete the registry, with the ibee CLI.
set -euo pipefail

# Registry names are global and never reused, even after a delete, so the example adds a random suffix.
NAME=${IBEE_REGISTRY_NAME:-example-$(od -An -N4 -tx1 /dev/urandom | tr -d ' \n')}
ibee --json registries name-check "$NAME" | jq -e .available >/dev/null || { echo "$NAME is taken" >&2; exit 1; }

# The storage plan is billed monthly; Billing must approve it (exit 13, 403 billing_resource_not_eligible, otherwise).
REGISTRY_ID=$(ibee --json registries create --registry-name "$NAME" --confirm-registry-name "$NAME" \
  --billing-catalog "$(jq -nc --arg sku "$IBEE_REGISTRY_SKU_CODE" '{sku_code: $sku}')" | jq -r .registry_id)
while [ "$(ibee --json registries get "$REGISTRY_ID" | jq -r .observed_state)" = PROVISIONING ]; do sleep 5; done
ibee --json registries get "$REGISTRY_ID" | jq -r '"\(.registry_name) is \(.observed_state): push to registry.ibee.ai/\(.registry_name)/IMAGE:TAG"'

# Docker logs in with a registry access token. Its secret is in this answer only: give it to
# `docker login --password-stdin` or your secret store, and never print it or commit it.
TOKEN=$(ibee --json registries tokens create "$REGISTRY_ID" --token-name "$NAME-push" --permission PULL_PUSH --expires-in-days 1)
jq -r '"Access token \(.token_name): docker login registry.ibee.ai --username '"'"'\(.username)'"'"' --password-stdin"' <<<"$TOKEN"
TOKEN_ID=$(jq -r .token_id <<<"$TOKEN")
unset TOKEN

ibee --json registries repositories list "$REGISTRY_ID" | jq -r '"\(.total) repositories"'

ibee --json registries tokens revoke "$REGISTRY_ID" "$TOKEN_ID" --yes >/dev/null

# A registry must be empty before it is deleted (exit 15, 409 registry_not_empty, otherwise).
ibee --json registries delete "$REGISTRY_ID" --confirm-registry-name "$NAME" --yes | jq -r '"\(.registry_name): \(.deletion.state)"'
