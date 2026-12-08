"""Create a Kubernetes cluster, add, resize and delete a node pool, then delete the cluster."""

import os
import time

from ibee import Ibee, KubernetesAutoscaling, KubernetesClusterCreateNetwork_Create, KubernetesNodePoolCreate

client = Ibee()  # reads IBEE_TOKEN, IBEE_WORKSPACE_ID and IBEE_ENV
k8s = client.kubernetes
SITE_ID = os.environ["IBEE_SITE_ID"]
PLAN_CODE = os.environ["IBEE_WORKER_PLAN_CODE"]  # workers are cloud VMs: a plan's code at the site


def wait(answer):
    """Poll a Kubernetes operation until it finishes. Every change answers with its operation."""
    while True:
        op = k8s.get_kubernetes_operation(answer.operation.id)
        if op.state in ("succeeded", "failed", "cancelled"):
            print(f"{op.kind}: {op.state} {op.error_message or ''}")
            return op
        # phase is the step it's on; waiting_reason worker_capacity means it keeps trying for room.
        time.sleep(10)


plans = k8s.list_kubernetes_plans()
print(f"Sold at sites {plans.site_codes}; standard tier: {plans.tiers.standard}")

# Billing is asked first, for the tier, every pool and the new NAT gateway: a refusal is 402.
# The SDK sends a new Idempotency-Key with each change.
accepted = k8s.create_kubernetes_cluster(
    name="example-k8s",
    site_id=SITE_ID,
    kubernetes_version=os.environ.get("IBEE_KUBERNETES_VERSION", "v1.37.1"),
    tier="standard",
    network=KubernetesClusterCreateNetwork_Create(),  # a new NAT VPC and NAT gateway for the cluster
    connectivity="nat",
    node_pools=[KubernetesNodePoolCreate(name="workers", sku_code=PLAN_CODE, replicas=1)],
)
wait(accepted)
cluster = k8s.get_kubernetes_cluster(accepted.cluster.id)
print(f"{cluster.name} is {cluster.state}, Kubernetes {cluster.kubernetes_version}, pools {[p.name for p in cluster.node_pools]}")

# The kubeconfig gives administrator access to the cluster: never print it, log it or commit it.
kubeconfig_file = os.environ.get("IBEE_KUBECONFIG_FILE")
if kubeconfig_file:
    kubeconfig = k8s.get_kubernetes_kubeconfig(cluster.id).kubeconfig
    with os.fdopen(os.open(kubeconfig_file, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as f:
        f.write(kubeconfig)
    print(f"Wrote {kubeconfig_file}; watch the nodes with: KUBECONFIG={kubeconfig_file} kubectl get nodes -w")

# Add a pool, let it autoscale between 1 and 2 workers, then remove it.
added = k8s.create_kubernetes_node_pool(cluster.id, name="extra", sku_code=PLAN_CODE, replicas=1)
wait(added)
pool_id = added.operation.node_pool_id
wait(k8s.update_kubernetes_node_pool(cluster.id, pool_id, autoscaling=KubernetesAutoscaling(min_replicas=1, max_replicas=2)))
wait(k8s.delete_kubernetes_node_pool(cluster.id, pool_id))

# The preview lists what the cluster created. The delete removes only what you choose: name load
# balancers and volumes by ID, or send {"all": True} for everything the cluster made. A chosen VPC or
# NAT gateway is kept while something else uses it. Volumes you keep stay billed in Block Storage.
preview = k8s.get_kubernetes_cluster_delete_preview(cluster.id)
print(f"Created for the cluster: VPC {preview.vpc and preview.vpc.id}, NAT gateway {preview.nat_gateway and preview.nat_gateway.id}")
for lb in preview.load_balancers or []:
    print(f"Load balancer {lb.id} {lb.name or ''} {lb.public_ip or ''}")
for volume in preview.volumes or []:
    print(f"Volume {volume.id} {volume.name or ''} {volume.size_gib or ''} GiB (claim {volume.claim or '-'})")

# This example made the cluster only to show the API, so everything it made goes with it.
deleted = k8s.delete_kubernetes_cluster(cluster.id, delete={"all": True})
print(f"Deletion: {deleted.deletion.state}")
wait(deleted)
