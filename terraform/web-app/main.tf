# Two Cloud VMs behind a regional HTTP load balancer, with a firewall that allows HTTP.

terraform {
  required_version = ">= 1.11.0"
  required_providers {
    ibee = { source = "devs-ibee/ibee", version = "~> 0.12.0" }
  }
}

provider "ibee" {} # reads IBEE_TOKEN and IBEE_WORKSPACE_ID

variable "site_id" {
  type = string
}

variable "plan_id" {
  type        = string
  description = "VM plan. Change it and apply again to resize the VMs in place."
}

variable "template_id" {
  type = string
}

variable "os_distro" {
  type        = string
  default     = "ubuntu"
  description = "The image's os_distro."
}

variable "os_type" {
  type        = string
  default     = "linux"
  description = "The image's os_type."
}

variable "ssh_key_ids" {
  type    = set(string)
  default = []
}

resource "ibee_cloud_vm" "web" {
  count = 2

  name             = "web-${count.index + 1}"
  site_id          = var.site_id
  plan_id          = var.plan_id
  template_id      = var.template_id
  os_distro        = var.os_distro
  os_type          = var.os_type
  billing_interval = "HOURLY"
  ssh_key_ids      = var.ssh_key_ids

  # The API needs this to destroy a VM with an automatically assigned public IP.
  delete_public_ip_action = "release"
}

resource "ibee_firewall_group" "web" {
  name = "web"
}

resource "ibee_firewall_rule" "http" {
  firewall_group_id = ibee_firewall_group.web.id
  direction         = "ingress"
  protocol          = "tcp"
  port_start        = 80
  port_end          = 80
  remote_targets    = ["0.0.0.0/0"]
  action            = "allow"
}

resource "ibee_firewall_attachment" "web" {
  count = 2

  firewall_group_id = ibee_firewall_group.web.id
  vm_id             = ibee_cloud_vm.web[count.index].id
  depends_on        = [ibee_firewall_rule.http]
}

data "ibee_load_balancer_regions" "available" {}

# Port 80 goes to both VMs, by VM ID. Each load balancer node is billed per hour.
resource "ibee_load_balancer" "web" {
  name         = "web"
  region_id    = data.ibee_load_balancer_regions.available.ids[0]
  traffic_type = "http"

  listeners = [{
    name         = "http"
    protocol     = "HTTP"
    port         = 80
    target_group = "web"
  }]

  target_groups = [{
    name         = "web"
    protocol     = "HTTP"
    targets      = [for vm in ibee_cloud_vm.web : { kind = "vm", resource_id = vm.id, port = 80 }]
    health_check = { protocol = "HTTP", path = "/" }
  }]
}

output "load_balancer_id" {
  value = ibee_load_balancer.web.id
}

output "vm_public_ips" {
  value = ibee_cloud_vm.web[*].public_ip
}
