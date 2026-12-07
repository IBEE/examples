#!/usr/bin/env bash
# Read Managed Kubernetes with curl: where it is sold, the clusters, and what a cluster's delete can remove.
set -euo pipefail

API="${IBEE_API_URL:-https://api.ibee.ai/v1}"   # https://api.ibee.co.in/v1 for development
auth=(-H "Authorization: Bearer $IBEE_TOKEN")
ws="workspace_id=$IBEE_WORKSPACE_ID"

# Sites that sell clusters, and each tier's price per cluster-hour.
curl -sS --fail-with-body "${auth[@]}" "$API/kubernetes/plans?$ws" | jq '{siteCodes, tiers}'
curl -sS --fail-with-body "${auth[@]}" "$API/kubernetes/clusters?$ws" |
  jq '.items[] | {id, name, state, tier, node_pools: [.node_pools[] | {name, sku_code, replicas, autoscaling}]}'

if [ -n "${IBEE_CLUSTER_ID:-}" ]; then
  # The VPC, subnet, NAT gateway, firewall group and volumes the cluster uses.
  curl -sS --fail-with-body "${auth[@]}" "$API/kubernetes/clusters/$IBEE_CLUSTER_ID/resources?$ws" | jq .
  # What the cluster created, which a delete may also remove.
  curl -sS --fail-with-body "${auth[@]}" "$API/kubernetes/clusters/$IBEE_CLUSTER_ID/delete-preview?$ws" | jq .
fi
