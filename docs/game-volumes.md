# Game world volumes

`infra/game-volumes` owns the Hetzner volumes of every enabled game, in its own state. `infra/game-servers` finds them by label and creates a PV reserved for each game's PVC, so a rebuilt cluster reattaches the same worlds.

Every game is listed in `infra/game-volumes/variables.tf`; add new ones there. Disabled games have no volume and cost nothing.

| Goal | Steps |
|---|---|
| First start | `enabled = true` → apply `game-volumes` → apply `game-servers` → `replicas: 1` |
| Stop paying for the server | destroy `game-servers` ([cluster-destroy.md](cluster-destroy.md)); volumes stay |
| Play again | recreate `game-servers` |
| Erase a world | game stopped → `protected = false` → apply → `enabled = false` → apply `game-volumes`, then `game-servers` |

**Enable the volume before setting `replicas: 1`.** Otherwise the CSI driver creates a randomly named volume and the game binds to that one instead.

While a game is `protected` (the default), Hetzner refuses to delete its volumes.

**Dune has a second switch.** It claims its volumes even while the world is stopped (`DUNE_STOP`), so `suspend: true` in `k8s/clusters/game-servers/resource-set.yaml` keeps it off new clusters. To play: enable its volumes here first, then set `suspend: false`. Suspending does not remove a Dune that is already deployed.
