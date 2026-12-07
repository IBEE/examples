"""Create a VPU VM, read it, stop and start it, and delete it."""

import os
import time

from ibee import Ibee

client = Ibee()  # reads IBEE_TOKEN, IBEE_WORKSPACE_ID and IBEE_ENV
SITE_ID = os.environ["IBEE_SITE_ID"]


def wait(accepted):
    """Poll a VM operation until it finishes."""
    while True:
        op = client.cloud_vms.get_compute_operation(accepted.operation_id)
        if op.status in ("succeeded", "failed", "cancelled", "timed_out"):
            print(f"{op.action}: {op.status} {op.error_message or ''}")
            return op
        time.sleep(15)


# VPU plans are sold hourly. The request repeats the plan's size, card model and price, so read it first.
plans = client.compute_catalog.list_compute_plans(vm_type="vpu", site_id=SITE_ID, billing_interval="HOURLY").plans
plan = next(p for p in plans if p.plan_id == os.environ["IBEE_VPU_PLAN_ID"])
images = client.compute_catalog.list_compute_images(vm_type="vpu", site_id=SITE_ID).images
image = next(i for i in images if i.template_id == os.environ["IBEE_VPU_TEMPLATE_ID"])

# billing_catalog is the plan's billing_catalog with its HOURLY billing_options entry merged in.
hourly = next(o for o in plan.billing_catalog["billing_options"] if o["billing_interval"] == "HOURLY")
ssh_key = os.environ.get("IBEE_SSH_PUBLIC_KEY")  # a public key to log in with, such as ~/.ssh/id_ed25519.pub

accepted = client.vpu_vms.create_vpu_vm(
    name="example-vpu",
    site_id=SITE_ID,
    plan_id=plan.plan_id,
    cpu=plan.cpu,
    ram_mb=plan.ram_mb,
    disk_gb=plan.disk_gb,
    vpu_model=plan.vpu_model,
    vpu_count=1,
    template_id=image.template_id,
    os_type="linux",
    os_distro=image.os_distro,
    billing_catalog={**plan.billing_catalog, **hourly},
    **({"ssh_keys": [ssh_key]} if ssh_key else {}),
)
wait(accepted)

vm = client.vpu_vms.get_vpu_vm(accepted.vm_id)
print(f"{vm.name} is {vm.status}: {vm.vpu_count} x {vm.vpu_model}, public IP {vm.public_ip}")

wait(client.vpu_vms.stop_vpu_vm(vm.id))
wait(client.vpu_vms.start_vpu_vm(vm.id))

wait(client.vpu_vms.delete_vpu_vm(vm.id, public_ip_action="release"))
