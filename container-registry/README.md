# Container Registry

Build an image, push it to your IBEE registry, and pull it back. Create the registry and an access token in the portal (or with `ibee registries create` and `ibee registries tokens create`), then use Docker.

1. In the [portal](https://portal.ibee.ai), open **Infrastructure → Container Registry** and create a registry, for example `acme-apps`.
2. Create a registry access token (**Pull and push**) and save its username and token; the token is shown only once.

```bash
export IBEE_REGISTRY_NAME=acme-apps
export IBEE_REGISTRY_USERNAME='<registry-username>'   # contains a $, so use single quotes
export IBEE_REGISTRY_TOKEN='<access-token>'
bash push.sh
```

On a server or in Kubernetes, log in to `registry.ibee.ai` with a **Pull only** token and use the image `registry.ibee.ai/<registry>/web:<tag>`.

## With the SDKs and CLI

`main.py`, `index.ts` and `cli.sh` create a registry with a random `example-…` name (registry names are global and never reused), wait until it is `ACTIVE`, create a one-day **Pull and push** access token for Docker, list the repositories, then revoke the token and delete the registry.

```bash
export IBEE_REGISTRY_SKU_CODE=...   # the storage plan's SKU, sent as billing_catalog.sku_code
export IBEE_REGISTRY_NAME=...       # optional: a name of your own instead of example-…

python3 main.py      # Python SDK
npx tsx index.ts     # TypeScript SDK
bash cli.sh          # ibee CLI
```

The access token's secret is returned once, by the create. The examples never print it; pipe it to `docker login --password-stdin` or your secret store. A registry must be empty before it can be deleted.

Token scopes: `container-registry.read`, `container-registry.write`. The storage plan is billed monthly. Guide: [Container Registry](https://ibee.ai/docs/tools/container-registry).
