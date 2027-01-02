# Hermes

[Hermes Agent](https://github.com/NousResearch/hermes-agent) on its own node in the `tools` cluster. One Hermes runs all agents. It runs in an [Agent Sandbox](https://github.com/kubernetes-sigs/agent-sandbox) `Sandbox` under gVisor.

| In git | On the volume, backed up daily |
|---|---|
| version, settings, agents' roles and skills | chats, memory, files |

Git wins: a restart overwrites changes Hermes made to files that come from git.

## Updates

Any change here (version, settings, agents, keys) makes `scripts/start.sh` ask Hermes to stop once it is idle. Agent Sandbox then starts a new pod. Running chats, scheduled jobs and background agents finish first.

- **Update stuck:** after 24 hours of waiting, the pod turns not ready and `HermesNotReady` fires.
- **Restart now, cutting off work after 5 minutes:** `kubectl delete pod -n hermes hermes`.
- **Other changes to `sandbox.yaml`** (not the image or memory limit) only apply to a new pod. Delete the pod.

## Image

`image/Dockerfile` adds `gh` to the official image, [as Hermes recommends](https://hermesagent.com/docs/user-guide/docker). Add other tools there too.

1. Renovate updates the Hermes version in the Dockerfile.
2. On `main`, CI publishes the image under the same version, with the newest `gh`. A version that exists is not built again.
3. Renovate puts the new tag in `sandbox.yaml`, and Hermes restarts when idle.

## Add an agent

1. Create `agents/<name>/` with `distribution.yaml`, `SOUL.md` and `config.yaml`.
2. Add it to `configMapGenerator` in `kustomization.yaml` and to the `git` volume in `sandbox.yaml`. Skills and schedules work the same way, for example `path: agents/<name>/skills/<skill>/SKILL.md`.
3. Add `<name>.env` to `hermes-secret.yaml`, with a random `API_SERVER_KEY`. To chat with the agent directly, also add a Telegram bot of its own.

New schedules arrive paused: `hermes -p <name> cron list --all`, then resume them.

To remove an agent, undo these steps and run `hermes profile delete <name>` in the pod. That deletes its memory.

## Models

The orchestrator (Opus) is the one you chat with. It picks a level for each task it hands out: `quick`, `standard` or `deep`, set in `config/config.yaml`. Long coding jobs go to `coder` through the task board.

## Logins

- **Claude:** no API key. Hermes proves its Kubernetes identity to the Pocket ID client `hermes`, and Anthropic trusts Pocket ID ([workload identity federation](https://platform.claude.com/docs/en/manage-claude/workload-identity-federation)). So Anthropic knows nothing about the cluster, and the same client can serve other providers. `scripts/claude-login.py` does both steps, and all agents share the login. If Pocket ID is down, Claude stops working within the hour.
- **GitHub:** the app `hermes-idarlafish`. External Secrets turns its key into a one-hour token for `gh`, which also logs in `git`. Agents never see the key. `main` here needs the owner's approval. Keep it that way: Flux deploys whatever lands there. The app `renovate-approve` approves Renovate's automatic updates, so Renovate needs no exception from the rule.
- **Telegram:** the bot token is in `hermes-secret.yaml`, and agents can read it.

Set up by hand: the federated credential in Pocket ID, the issuer, rule and spending limit in the Claude Console, the GitHub app and the branch rule. Pocket ID stores the cluster's public keys, so a rebuilt cluster needs its new issuer address and `kubectl get --raw /openid/v1/jwks` there. Nothing changes at Anthropic.

To change a secret: `sops k8s/apps/hermes/hermes-secret.yaml` or `github-app-secret.yaml`.

## Network

DNS and the public internet only. The cluster, private networks and the Kubernetes API are blocked.

## Restore

See [disaster-recovery.md](../../../docs/disaster-recovery.md#restore-one-app). If a database is corrupt, restore Hermes' own backup, made before every Velero backup: `hermes import /opt/data/backups/<file>.zip` in the pod, then delete the pod.

## Debugging

`kubectl port-forward` does not work under gVisor, and `kubectl exec` can hang after the command ends. Turn gVisor off by removing `runtimeClassName` from `sandbox.yaml`.
