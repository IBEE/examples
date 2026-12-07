// Create a registry and a push token for Docker, list its repositories, then revoke the token and delete the registry.
import { randomBytes } from "node:crypto";
import { Ibee, IbeeError } from "ibee-sdk";

const ibee = new Ibee(); // reads IBEE_TOKEN, IBEE_WORKSPACE_ID and IBEE_ENV
const cr = ibee.containerRegistry;
const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// Registry names are global and never reused, even after a delete, so the example adds a random suffix.
const name = process.env.IBEE_REGISTRY_NAME || `example-${randomBytes(4).toString("hex")}`;
const check = await cr.checkContainerRegistryNameAvailability({ registry_name: name });
if (!check.available) throw new Error(`${name} is taken; free names close to it: ${check.suggestions}`);

// The storage plan is billed monthly; Billing must approve it (403 billing_resource_not_eligible otherwise).
let registry = await cr.createContainerRegistry({
  registry_name: name,
  confirm_registry_name: name,
  billing_catalog: { sku_code: process.env.IBEE_REGISTRY_SKU_CODE! },
});
const registry_id = registry.registry_id;
while (registry.observed_state === "PROVISIONING") {
  await sleep(5_000);
  registry = await cr.getContainerRegistry({ registry_id });
}
console.log(`${name} is ${registry.observed_state}: push to registry.ibee.ai/${name}/IMAGE:TAG`);

// Docker logs in with a registry access token. Its secret is in this answer only: give it to
// `docker login --password-stdin` or your secret store, and never print it or commit it.
const token = await cr.createContainerRegistryAccessToken({
  registry_id,
  token_name: `${name}-push`,
  permission: "PULL_PUSH",
  expires_in_days: 1,
});
console.log(`Access token ${token.token_name}: docker login registry.ibee.ai --username '${token.username}' --password-stdin`);

const repositories = await cr.listContainerRegistryRepositories({ registry_id });
console.log(`${repositories.total} repositories`);

await cr.revokeContainerRegistryAccessToken({ registry_id, token_id: token.token_id });

// A registry must be empty before it is deleted (409 registry_not_empty otherwise).
await cr.deleteContainerRegistry({ registry_id, confirm_registry_name: name });
for (;;) {
  try {
    if ((await cr.getContainerRegistry({ registry_id })).observed_state === "DELETED") break;
  } catch (error) {
    if (error instanceof IbeeError && error.statusCode === 404) break;
    throw error;
  }
  await sleep(5_000);
}
console.log(`${name} deleted`);
