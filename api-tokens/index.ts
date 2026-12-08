// Create a short-lived API token with one scope for one workspace, read it, and revoke it.
import { Ibee } from "ibee-sdk";

const ibee = new Ibee(); // reads IBEE_TOKEN, IBEE_WORKSPACE_ID and IBEE_ENV
const tokens = ibee.apiTokens;

// A new token gets at most the calling token's scopes, workspaces and expiry.
const { items: scopes } = await tokens.listScopes();
console.log(`${scopes.length} scopes, for example vm.read: ${scopes.find((s) => s.scope === "vm.read")?.description}`);
for (const token of (await tokens.list()).items.slice(0, 5)) {
  console.log(`${token.name}: ${token.status}, ${token.token_prefix}…, expires ${token.expires_at}`);
}

const created = await tokens.create({
  name: "example-read-only",
  description: "IBEE examples: read VMs for one day",
  scopes: ["vm.read"],
  workspace_ids: [process.env.IBEE_WORKSPACE_ID!],
  expires_at: new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString(),
});
// created.token holds the value, and only this answer has it: store it in your secret store now.
// Never print it, log it or commit it. The prefix is enough to recognise it later.
console.log(`Created ${created.name} (${created.token_prefix}…) with ${created.scopes}, expires ${created.expires_at}`);

console.log(`Read back: ${(await tokens.get({ token_id: created.id })).status}`);

// A revoked token stops working on its next call and stays listed as revoked.
const revoked = await tokens.delete({ token_id: created.id });
console.log(`${revoked.id}: ${revoked.status} at ${revoked.revoked_at}`);
