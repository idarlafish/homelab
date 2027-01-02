# Disaster recovery

| Layer | Tool | Restore with |
|---|---|---|
| Cluster and volumes | Tofu (`infra/<cluster>/`) | `tofu apply` |
| Manifests | Flux, from git | automatic |
| App data | Velero → R2, prefix `velero/` | `velero restore create` |

Not backed up: etcd (`kube-system/talos-backup` is suspended), Talos machine secrets (only in Tofu state), the monitoring volume (14 days of metrics and logs), and R2 itself.

Volumes are encrypted with a key held in Tofu state. Without the state, restore from Velero.

## Backups

Schedules in `k8s/apps/velero/schedules-*/` run daily at 03:00 UTC and keep 14 days. Pod annotations add database dumps for booklore, hermes, pocket-id and vaultwarden, and a save flush for minecraft.

- **Games:** volume data is only captured while the pod runs. Back up before stopping: `velero backup create <game>-<timestamp> --from-schedule <game> --wait`.
- **Never add R2 lifecycle rules.** Kopia deduplicates, so old blobs are still used by new backups.

## Test a backup

Does not touch the live namespace. Cannot restore volumes, because static PVs are bound by name.

```sh
velero restore create drill-$(date +%s) --from-backup <backup> \
  --namespace-mappings <ns>:<ns>-restore --include-resources configmaps,secrets --wait
kubectl delete ns <ns>-restore
```

## Restore one app

```sh
flux suspend kustomization <app>
kubectl delete ns <ns>
velero restore create incident-$(date +%s) --from-backup <backup> --wait
flux resume kustomization <app>
```

The PV survives (`Retain`) and the restored PVC binds to it again.

## Rebuild the cluster

1. `tofu apply`: see [AGENTS.md](../AGENTS.md#environment).
2. Wait for Flux: `flux get kustomizations -A`.
3. Restore `booklore`, `hermes`, `pocket-id` and `vaultwarden` from their latest backups.

## Check the result

- pocket-id: log in to Grafana. If the database is corrupt, run `pocket-id import --path /app/data/pocket-id-export.zip`.
- booklore: book count, open a book.
- hermes: ask an agent about an earlier chat. For a corrupt database, see its [runbook](../k8s/apps/hermes/README.md#restore).
- vaultwarden: log in and unlock. If `db.sqlite3` is missing or corrupt, rename the newest `db_*.sqlite3` to `db.sqlite3`.

## Kopia maintenance failures

**Backups stuck in `Deleting` with `BLOB not found`** (alert `VeleroBackupDeletionFailing`): stale cache in the velero pod. The `velero-cache-reset` CronJob clears it daily at 02:50 UTC.

**One `<ns>-r2-kopia-maintain-job` fails every ~24h while hourly runs pass:** a snapshot whose Backup is gone lost its root, and its `velero-pin` blocks garbage collection. It never heals by itself. Use a `kopia/kopia` pod in the velero namespace with `velero-credentials` (key `cloud`) and `velero-repo-credentials` (`repository-password` as `KOPIA_PASSWORD`), connected to `s3://tools-backups` prefix `velero/kopia/<ns>/`, one repo per pod:

1. `kopia snapshot verify --verify-files-percent=0` finds broken roots.
2. Orphans are repo manifest IDs minus every live PodVolumeBackup `.status.snapshotID` of that namespace. Abort if a live ID is missing from the repo or in the delete list.
3. `kopia snapshot delete <ids> --delete`.

Never run `kopia maintenance` by hand: Velero embeds a fork.
