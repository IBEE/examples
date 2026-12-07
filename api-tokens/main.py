"""Create a short-lived API token with one scope for one workspace, read it, and revoke it."""

import os
from datetime import datetime, timedelta, timezone

from ibee import Ibee

client = Ibee()  # reads IBEE_TOKEN, IBEE_WORKSPACE_ID and IBEE_ENV
tokens = client.api_tokens

# A new token gets at most the calling token's scopes, workspaces and expiry.
scopes = {s.scope: s.description for s in tokens.list_scopes().items}
print(f"{len(scopes)} scopes, for example vm.read: {scopes.get('vm.read')}")
for token in tokens.list().items[:5]:
    print(f"{token.name}: {token.status}, {token.token_prefix}…, expires {token.expires_at}")

created = tokens.create(
    name="example-read-only",
    description="IBEE examples: read VMs for one day",
    scopes=["vm.read"],
    workspace_ids=[os.environ["IBEE_WORKSPACE_ID"]],
    expires_at=datetime.now(timezone.utc) + timedelta(days=1),
)
# created.token holds the value, and only this answer has it: store it in your secret store now.
# Never print it, log it or commit it. The prefix is enough to recognise it later.
print(f"Created {created.name} ({created.token_prefix}…) with {created.scopes}, expires {created.expires_at}")

print(f"Read back: {tokens.get(created.id).status}")

# A revoked token stops working on its next call and stays listed as revoked.
revoked = tokens.delete(created.id)
print(f"{revoked.id}: {revoked.status} at {revoked.revoked_at}")
