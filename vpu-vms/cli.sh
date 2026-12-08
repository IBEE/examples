#!/usr/bin/env bash
# Create a VPU VM, read it, stop and start it, and delete it with the ibee CLI.
set -euo pipefail

# Poll a VM operation until it finishes.
wait_op() {
  while true; do
    op=$(ibee --json ops get "$1")
    case $(jq -r .status <<<"$op") in
      succeeded | failed | cancelled | timed_out) jq -r '"\(.action): \(.status) \(.error_message // "")"' <<<"$op"; return ;;
    esac
    sleep 15
  done
}

# VPU plans are sold hourly. The request repeats the plan's size and card model and the image's OS.
read -r CPU RAM_MB DISK_GB VPU_MODEL < <(ibee --json compute plans --vm-type vpu --site-id "$IBEE_SITE_ID" --billing-interval HOURLY |
  jq -r --arg id "$IBEE_VPU_PLAN_ID" '.plans[] | select(.plan_id == $id) | "\(.cpu) \(.ram_mb) \(.disk_gb) \(.vpu_model)"')
read -r OS_DISTRO < <(ibee --json compute images --vm-type vpu --site-id "$IBEE_SITE_ID" |
  jq -r --arg id "$IBEE_VPU_TEMPLATE_ID" '.images[] | select(.template_id == $id) | .os_distro')

# --billing-interval HOURLY sends the plan's billing_catalog with its HOURLY option merged in.
# IBEE_SSH_PUBLIC_KEY is an optional public key to log in with, such as ~/.ssh/id_ed25519.pub.
CREATED=$(ibee --json vpus create --name example-vpu --site-id "$IBEE_SITE_ID" \
  --plan-id "$IBEE_VPU_PLAN_ID" --cpu "$CPU" --ram-mb "$RAM_MB" --disk-gb "$DISK_GB" \
  --vpu-model "$VPU_MODEL" --vpu-count 1 \
  --template-id "$IBEE_VPU_TEMPLATE_ID" --os-type linux --os-distro "$OS_DISTRO" \
  --billing-interval HOURLY ${IBEE_SSH_PUBLIC_KEY:+--ssh-keys "$IBEE_SSH_PUBLIC_KEY"})
wait_op "$(jq -r .operation_id <<<"$CREATED")"
VM_ID=$(jq -r .vm_id <<<"$CREATED")

ibee --json vpus get "$VM_ID" | jq -r '"\(.name) is \(.status): \(.vpu_count) x \(.vpu_model), public IP \(.public_ip)"'

wait_op "$(ibee --json vpus stop "$VM_ID" | jq -r .operation_id)"
wait_op "$(ibee --json vpus start "$VM_ID" | jq -r .operation_id)"

wait_op "$(ibee --json vpus delete "$VM_ID" --public-ip-action release --yes | jq -r .operation_id)"
