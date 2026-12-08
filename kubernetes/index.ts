// Create a Kubernetes cluster, add, resize and delete a node pool, then delete the cluster.
import { openSync, writeSync, closeSync } from "node:fs";
import { Ibee } from "ibee-sdk";

const ibee = new Ibee(); // reads IBEE_TOKEN, IBEE_WORKSPACE_ID and IBEE_ENV
const k8s = ibee.kubernetes;
const site_id = process.env.IBEE_SITE_ID!;
const sku_code = process.env.IBEE_WORKER_PLAN_CODE!; // workers are cloud VMs: a plan's code at the site

/** Poll a Kubernetes operation until it finishes. Every change answers with its operation. */
async function wait({ operation }: { operation: { id: string } }) {
  for (;;) {
    const op = await k8s.getKubernetesOperation({ operation_id: operation.id });
    if (["succeeded", "failed", "cancelled"].includes(op.state)) {
      return console.log(`${op.kind}: ${op.state} ${op.error_message ?? ""}`);
    }
    // phase is the step it's on; waiting_reason worker_capacity means it keeps trying for room.
    await new Promise((resolve) => setTimeout(resolve, 10_000));
  }
}

const plans = await k8s.listKubernetesPlans();
console.log(`Sold at sites ${plans.siteCodes.join(", ")}; standard tier:`, plans.tiers.standard);

// Billing is asked first, for the tier, every pool and the new NAT gateway: a refusal is 402.
// The SDK sends a new Idempotency-Key with each change.
const accepted = await k8s.createKubernetesCluster({
  name: "example-k8s",
  site_id,
  kubernetes_version: process.env.IBEE_KUBERNETES_VERSION ?? "v1.37.1",
  tier: "standard",
  network: { mode: "create" }, // a new NAT VPC and NAT gateway for the cluster
  connectivity: "nat",
  node_pools: [{ name: "workers", sku_code, replicas: 1 }],
});
await wait(accepted);
const cluster = await k8s.getKubernetesCluster({ cluster_id: accepted.cluster.id });
console.log(`${cluster.name} is ${cluster.state}, Kubernetes ${cluster.kubernetes_version}, pools ${cluster.node_pools.map((p) => p.name)}`);

// The kubeconfig gives administrator access to the cluster: never print it, log it or commit it.
const kubeconfigFile = process.env.IBEE_KUBECONFIG_FILE;
if (kubeconfigFile) {
  const { kubeconfig } = await k8s.getKubernetesKubeconfig({ cluster_id: cluster.id });
  const fd = openSync(kubeconfigFile, "w", 0o600);
  writeSync(fd, kubeconfig);
  closeSync(fd);
  console.log(`Wrote ${kubeconfigFile}; watch the nodes with: KUBECONFIG=${kubeconfigFile} kubectl get nodes -w`);
}

// Add a pool, let it autoscale between 1 and 2 workers, then remove it.
const added = await k8s.createKubernetesNodePool({ cluster_id: cluster.id, body: { name: "extra", sku_code, replicas: 1 } });
await wait(added);
const node_pool_id = added.operation.node_pool_id!;
await wait(await k8s.updateKubernetesNodePool({ cluster_id: cluster.id, node_pool_id, autoscaling: { min_replicas: 1, max_replicas: 2 } }));
await wait(await k8s.deleteKubernetesNodePool({ cluster_id: cluster.id, node_pool_id }));

// The preview lists what the cluster created. The delete removes only what you choose: name load
// balancers and volumes by ID, or send { all: true } for everything the cluster made. A chosen VPC or
// NAT gateway is kept while something else uses it. Volumes you keep stay billed in Block Storage.
const preview = await k8s.getKubernetesClusterDeletePreview({ cluster_id: cluster.id });
console.log(`Created for the cluster: VPC ${preview.vpc?.id}, NAT gateway ${preview.nat_gateway?.id}`);
for (const lb of preview.load_balancers ?? []) {
  console.log(`Load balancer ${lb.id} ${lb.name ?? ""} ${lb.public_ip ?? ""}`);
}
for (const volume of preview.volumes ?? []) {
  console.log(`Volume ${volume.id} ${volume.name ?? ""} ${volume.size_gib ?? ""} GiB (claim ${volume.claim ?? "-"})`);
}

// This example made the cluster only to show the API, so everything it made goes with it.
const deleted = await k8s.deleteKubernetesCluster({ cluster_id: cluster.id, delete: { all: true } });
console.log(`Deletion: ${deleted.deletion.state}`);
await wait(deleted);
