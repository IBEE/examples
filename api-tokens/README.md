# API tokens

Create a platform API token with an API token: one scope (`vm.read`), one workspace and a one-day expiry. Read it back, then revoke it. Use this to hand a CI job or a script a token with less access than your own.

```bash
python3 main.py      # Python SDK
npx tsx index.ts     # TypeScript SDK
bash cli.sh          # ibee CLI
```

A new token never gets more than the calling token: each scope must be one it holds (`403` `scope_not_held`), each workspace one it can reach (`workspace_not_held`), and the expiry no later than its own (`expiry_exceeds_parent`). Leave out `workspace_ids` or `expires_at` to copy the calling token's.

The value is returned once, in `token`, by the create. These examples never print it: store it in your secret store as soon as you create it. Lists and reads show only its `token_prefix`. A revoked token stops working on its next call.

Token scopes: `api-tokens.read`, `api-tokens.write`, and `vm.read` to hand on. The token's user must be an organization Owner or Admin. Guide: [API tokens with the API](https://ibee.ai/docs/tools/api-tokens/api).
