# Kubernetes

Create a Managed Kubernetes cluster, add a node pool, let it autoscale, remove it, then delete the cluster with everything it made (VPC, NAT gateway, load balancers and volumes). `api.sh` only reads, with `curl`.

```bash
export IBEE_SITE_ID=...            # a site whose site_code is in: ibee kubernetes plans
export IBEE_WORKER_PLAN_CODE=...   # a cloud plan's code at the site: ibee compute plans --vm-type cloud --site-id $IBEE_SITE_ID
export IBEE_KUBECONFIG_FILE=example-k8s.kubeconfig   # optional: write the kubeconfig (mode 0600)

python3 main.py      # Python SDK
npx tsx index.ts     # TypeScript SDK
bash cli.sh          # ibee CLI
bash api.sh          # curl: plans and clusters; set IBEE_CLUSTER_ID for one cluster's resources and delete preview
```

`IBEE_KUBERNETES_VERSION` defaults to `v1.37.1`. While the extra pool scales, `KUBECONFIG=example-k8s.kubeconfig kubectl get nodes -w` shows its workers join. The kubeconfig gives administrator access: keep it out of source control, logs and chat.

The create uses `network` `{"mode": "create"}`, which makes a new NAT VPC and a NAT gateway (billed hourly). To use a NAT VPC you have, send `{"mode": "existing", "vpc_id": "...", "subnet_id": "..."}`; the delete then leaves it alone. Workers also appear in your cloud VM list with `managed_by` `kubernetes`; change them through their pool.

Token scopes: `kubernetes.read`, `kubernetes.write`. This creates a billable cluster (the tier per cluster-hour, workers at their cloud plan's price, the NAT gateway) for about 20 minutes. Guide: [Manage clusters with the API](https://ibee.ai/docs/infrastructure/kubernetes/manage-clusters-with-the-api).
