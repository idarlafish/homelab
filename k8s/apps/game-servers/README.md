# Game servers

Each regular game is one `game.yaml` (plus its secret). `template/resourceset.yaml` turns it into a ConfigMap, Service and StatefulSet, and `../velero/schedules-game-servers/games.yaml` gives it a daily backup. Dune Awakening has its own manifests.

- **Start or stop:** `replicas` in `game.yaml`.
- **Add a game:** copy a folder, list it in `k8s/clusters/game-servers/resource-set.yaml`, and add its volume to `infra/game-volumes/variables.tf` (claim: `<volume>-<game>-0`).
- **Never rename a volume** of a game with a saved world: the claim name comes from it.

| `game.yaml` field | Meaning |
|---|---|
| `config` | Environment variables |
| `secrets` | Variable name → key in `<game>-secrets` |
| `memoryLimit` | Defaults to `memory` |
| `volumes` | Without `size`, a temporary folder |
| `probe`, `startupMinutes` | Health check and how long the first start may take |
| `pod` | Extra pod fields, such as init containers |
| `backupHooks` | Velero hooks |
