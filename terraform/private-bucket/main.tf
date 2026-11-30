# A private bucket and an S3 key scoped to it.

terraform {
  required_version = ">= 1.11.0"
  required_providers {
    ibee = { source = "devs-ibee/ibee", version = "~> 0.12.0" }
  }
}

provider "ibee" {} # reads IBEE_TOKEN and IBEE_WORKSPACE_ID

variable "bucket_name" {
  type = string
}

variable "storage_region" {
  type        = string
  description = "Object Storage region, for example in-south-2 (not a compute site)."
}

variable "secret_namespace" {
  type        = string
  description = "Secret Manager namespace: 3 to 32 lowercase letters, digits or hyphens, unique across IBEE. It can't change later."
}

resource "ibee_bucket" "app" {
  name   = var.bucket_name
  region = var.storage_region
}

resource "ibee_s3_credential" "app" {
  name            = "${var.bucket_name}-app"
  permission_type = "object_rw"
  bucket_scope    = "specific"
  allowed_buckets = [ibee_bucket.app.name]
}

output "access_key_id" {
  value = ibee_s3_credential.app.id
}

# Keep the secret key out of logs: read it with `terraform output -raw secret_access_key`
# and store it in your application's secret store.
output "secret_access_key" {
  value     = ibee_s3_credential.app.secret_access_key
  sensitive = true
}

output "s3_access_key_id" {
  value = ibee_s3_credential.app.id
}

output "s3_secret_access_key" {
  value     = ibee_s3_credential.app.secret_access_key
  sensitive = true
}
