# VPU VMs

Create a VPU VM (a Linux VM with one video processing card), read it, stop and start it, then delete it. VPU VMs work like [Cloud VMs](../cloud-vms/) with VPU plans and images, billed hourly.

```bash
export IBEE_SITE_ID=...
export IBEE_VPU_PLAN_ID=...       # ibee compute plans --vm-type vpu --site-id $IBEE_SITE_ID
export IBEE_VPU_TEMPLATE_ID=...   # ibee compute images --vm-type vpu --site-id $IBEE_SITE_ID
export IBEE_SSH_PUBLIC_KEY="$(cat ~/.ssh/id_ed25519.pub)"   # optional: a key to log in with

python3 main.py      # Python SDK
npx tsx index.ts     # TypeScript SDK
bash cli.sh          # ibee CLI
```

The create repeats the plan's `cpu`, `ram_mb`, `disk_gb` and `vpu_model`; anything else answers `422`. `409` means the plan isn't sold at the site or no card of that model is free there. VPU VMs can't be resized: to change the plan, take a snapshot and restore it to a new VPU VM.

VPU VMs must be turned on for your organization, and your plan tier sets how many you can run. Token scopes: `vm.read`, `vm.write`. This creates a billable VPU VM. Guide: [Manage VPU VMs with the API](https://ibee.ai/docs/infrastructure/vpu-vms/manage-vpu-vms-with-the-api).
