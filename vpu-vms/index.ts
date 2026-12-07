// Create a VPU VM, read it, stop and start it, and delete it.
import { Ibee, type ComputeBillingSelection } from "ibee-sdk";

const ibee = new Ibee(); // reads IBEE_TOKEN, IBEE_WORKSPACE_ID and IBEE_ENV
const site_id = process.env.IBEE_SITE_ID!;

/** Poll a VM operation until it finishes. */
async function wait({ operation_id }: { operation_id: string }) {
  for (;;) {
    const op = await ibee.cloudVms.getComputeOperation({ operation_id });
    if (["succeeded", "failed", "cancelled", "timed_out"].includes(op.status)) {
      return console.log(`${op.action}: ${op.status} ${op.error_message ?? ""}`);
    }
    await new Promise((resolve) => setTimeout(resolve, 15_000));
  }
}

// VPU plans are sold hourly. The request repeats the plan's size, card model and price, so read it first.
const { plans } = await ibee.computeCatalog.listComputePlans({ vm_type: "vpu", site_id, billing_interval: "HOURLY" });
const plan = plans.find((p) => p.plan_id === process.env.IBEE_VPU_PLAN_ID)!;
const { images } = await ibee.computeCatalog.listComputeImages({ vm_type: "vpu", site_id });
const image = images.find((i) => i.template_id === process.env.IBEE_VPU_TEMPLATE_ID)!;

// billing_catalog is the plan's billing_catalog with its HOURLY billing_options entry merged in.
const catalog = plan.billing_catalog as Record<string, unknown>;
const hourly = (catalog.billing_options as Record<string, unknown>[]).find((o) => o.billing_interval === "HOURLY");
const billing_catalog = { ...catalog, ...hourly } as ComputeBillingSelection;
const sshKey = process.env.IBEE_SSH_PUBLIC_KEY; // a public key to log in with, such as ~/.ssh/id_ed25519.pub

const accepted = await ibee.vpuVms.createVpuVm({
  name: "example-vpu",
  site_id,
  plan_id: plan.plan_id,
  cpu: plan.cpu,
  ram_mb: plan.ram_mb,
  disk_gb: plan.disk_gb,
  vpu_model: plan.vpu_model!,
  vpu_count: 1,
  template_id: image.template_id,
  os_type: "linux",
  os_distro: image.os_distro,
  billing_catalog,
  ...(sshKey ? { ssh_keys: [sshKey] } : {}),
});
await wait(accepted);

const vm = await ibee.vpuVms.getVpuVm({ vm_id: accepted.vm_id });
console.log(`${vm.name} is ${vm.status}: ${vm.vpu_count} x ${vm.vpu_model}, public IP ${vm.public_ip}`);

await wait(await ibee.vpuVms.stopVpuVm({ vm_id: accepted.vm_id, body: {} }));
await wait(await ibee.vpuVms.startVpuVm({ vm_id: accepted.vm_id, body: {} }));

await wait(await ibee.vpuVms.deleteVpuVm({ vm_id: accepted.vm_id, body: { public_ip_action: "release" } }));
