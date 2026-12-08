#!/usr/bin/env bash
# Create a Kubernetes cluster, add, resize and delete a node pool, then delete the cluster, with the ibee CLI.
set -euo pipefail

# Poll a Kubernetes operation until it finishes. Every change answers with its operation.
wait_op() {
  while true; do
    op=$(ibee --json kubernetes operation "$1")
    case $(jq -r .state <<<"$op") in
      succeeded | failed | cancelled) jq -r '"\(.kind): \(.state) \(.error_message // "")"' <<<"$op"; return ;;
    esac
    sleep 10
  done
}

ibee --json kubernetes plans | jq -c '{siteCodes, standard: .tiers.standard}'

# Billing is asked first, for the tier, every pool and the new NAT gateway: a refusal exits 12 (402).
# network {"mode": "create"} makes a new NAT VPC and NAT gateway for the cluster.
CREATED=$(ibee --json kubernetes create --name example-k8s --site-id "$IBEE_SITE_ID" \
  --kubernetes-version "${IBEE_KUBERNETES_VERSION:-v1.37.1}" --tier standard \
  --network '{"mode": "create"}' --connectivity nat \
  --node-pools "$(jq -nc --arg sku "$IBEE_WORKER_PLAN_CODE" '[{name: "workers", sku_code: $sku, replicas: 1}]')")
wait_op "$(jq -r .operation.id <<<"$CREATED")"
CLUSTER_ID=$(jq -r .cluster.id <<<"$CREATED")
ibee --json kubernetes get "$CLUSTER_ID" | jq -r '"\(.name) is \(.state), Kubernetes \(.kubernetes_version)"'

# The kubeconfig gives administrator access to the cluster: never print it, log it or commit it.
if [ -n "${IBEE_KUBECONFIG_FILE:-}" ]; then
  (umask 077 && ibee --json kubernetes kubeconfig "$CLUSTER_ID" | jq -r .kubeconfig >"$IBEE_KUBECONFIG_FILE")
  echo "Wrote $IBEE_KUBECONFIG_FILE; watch the nodes with: KUBECONFIG=$IBEE_KUBECONFIG_FILE kubectl get nodes -w"
fi

# Add a pool, let it autoscale between 1 and 2 workers, then remove it.
ADDED=$(ibee --json kubernetes node-pools create "$CLUSTER_ID" --name extra --sku-code "$IBEE_WORKER_PLAN_CODE" --replicas 1)
wait_op "$(jq -r .operation.id <<<"$ADDED")"
POOL_ID=$(jq -r .operation.node_pool_id <<<"$ADDED")
wait_op "$(ibee --json kubernetes node-pools resize "$CLUSTER_ID" "$POOL_ID" \
  --autoscaling '{"min_replicas": 1, "max_replicas": 2}' | jq -r .operation.id)"
wait_op "$(ibee --json kubernetes node-pools delete "$CLUSTER_ID" "$POOL_ID" --yes | jq -r .operation.id)"

# The preview lists what the cluster created. The delete removes only what you choose: --load-balancer ID
# and --volume ID (repeatable), --vpc, --nat-gateway, or --all for everything the cluster made. A chosen
# VPC or NAT gateway is kept while something else uses it. Volumes you keep stay billed in Block Storage.
ibee --json kubernetes delete-preview "$CLUSTER_ID" | jq -c '{vpc: .vpc.id, nat_gateway: .nat_gateway.id, load_balancers: [.load_balancers[]?.id], volumes: [.volumes[]?.id]}'
# This example made the cluster only to show the API, so everything it made goes with it.
DELETED=$(ibee --json kubernetes delete "$CLUSTER_ID" --all --yes)
jq -r '"Deletion: \(.deletion.state)"' <<<"$DELETED"
wait_op "$(jq -r .operation.id <<<"$DELETED")"
