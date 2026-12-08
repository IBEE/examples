"""Create a registry and a push token for Docker, list its repositories, then revoke the token and delete the registry."""

import os
import secrets
import time

from ibee import ContainerRegistryBillingCatalog, Ibee, NotFoundError

client = Ibee()  # reads IBEE_TOKEN, IBEE_WORKSPACE_ID and IBEE_ENV
cr = client.container_registry

# Registry names are global and never reused, even after a delete, so the example adds a random suffix.
name = os.environ.get("IBEE_REGISTRY_NAME") or f"example-{secrets.token_hex(4)}"
check = cr.check_container_registry_name_availability(name)
if not check.available:
    raise SystemExit(f"{name} is taken; free names close to it: {check.suggestions}")

# The storage plan is billed monthly; Billing must approve it (403 billing_resource_not_eligible otherwise).
registry = cr.create_container_registry(
    registry_name=name,
    confirm_registry_name=name,
    billing_catalog=ContainerRegistryBillingCatalog(sku_code=os.environ["IBEE_REGISTRY_SKU_CODE"]),
)
while registry.observed_state == "PROVISIONING":
    time.sleep(5)
    registry = cr.get_container_registry(registry.registry_id)
print(f"{registry.registry_name} is {registry.observed_state}: push to registry.ibee.ai/{registry.registry_name}/IMAGE:TAG")

# Docker logs in with a registry access token. Its secret is in this answer only: give it to
# `docker login --password-stdin` or your secret store, and never print it or commit it.
token = cr.create_container_registry_access_token(
    registry.registry_id, token_name=f"{name}-push", permission="PULL_PUSH", expires_in_days=1
)
print(f"Access token {token.token_name}: docker login registry.ibee.ai --username '{token.username}' --password-stdin")

repositories = cr.list_container_registry_repositories(registry.registry_id)
print(f"{repositories.total} repositories")

cr.revoke_container_registry_access_token(registry.registry_id, token.token_id)

# A registry must be empty before it is deleted (409 registry_not_empty otherwise).
cr.delete_container_registry(registry.registry_id, confirm_registry_name=name)
while True:
    try:
        if cr.get_container_registry(registry.registry_id).observed_state == "DELETED":
            break
    except NotFoundError:
        break
    time.sleep(5)
print(f"{name} deleted")
