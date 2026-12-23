# Destroying a Talos cluster

Plain `tofu destroy` fails: the Talos secrets are protected, Kubernetes and Talos resources hang once the node is gone, and the Cloudflare Tunnel refuses deletion while connected.

> **On the tools clusters this deletes every volume too**; `Retain` does not prevent it. Game worlds are safe in `infra/game-volumes` ([game-volumes.md](game-volumes.md)).

`cluster_delete_protection` must be `false` and applied first. Set up the environment per [AGENTS.md](../AGENTS.md#environment), then:

```sh
ENV=tools-staging   # or tools, game-servers
RE='(^|\.)(kubernetes_[^.]+|helm_release)\.|module\.flux_bootstrap\.|(^|\.)talos_machine_(secrets|configuration_apply|bootstrap)|(^|\.)talos_cluster_kubeconfig'

# 1. Expect "0 to add, 0 to change, N to destroy"
tofu -chdir=infra/$ENV plan -destroy | grep "Plan:"

# 2. Forget everything that needs the cluster API. Not xargs: it strips the quotes in ["name"].
tofu -chdir=infra/$ENV state list | grep -E "$RE" \
  | while IFS= read -r addr; do tofu -chdir=infra/$ENV state rm "$addr"; done
tofu -chdir=infra/$ENV state list | grep -cE "$RE"   # expect 0

# 3. "This tunnel has active connections" is normal: retry every 60s
tofu -chdir=infra/$ENV destroy

# 4. Expect 0, and nothing left in the Hetzner console
tofu -chdir=infra/$ENV state list | wc -l
rm -f infra/$ENV/{kubeconfig,talosconfig}{,.bak}
```

To recreate it, use the two-phase apply in [AGENTS.md](../AGENTS.md#environment).
