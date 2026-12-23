# The volumes live in infra/game-volumes so destroying this cluster cannot touch them.
data "hcloud_volumes" "game" {
  with_selector = "cluster=game-servers,volume,namespace,claim"
}

resource "kubernetes_persistent_volume_v1" "game" {
  for_each = { for v in data.hcloud_volumes.game.volumes : v.labels.volume => v }

  metadata {
    name = "pv-${each.key}"
  }
  spec {
    capacity                         = { storage = "${each.value.size}Gi" }
    access_modes                     = ["ReadWriteOnce"]
    persistent_volume_reclaim_policy = "Retain"
    storage_class_name               = "hcloud-volumes"

    persistent_volume_source {
      csi {
        driver        = "csi.hetzner.cloud"
        volume_handle = each.value.id
        fs_type       = "ext4"
      }
    }

    claim_ref {
      namespace = each.value.labels.namespace
      name      = each.value.labels.claim
    }
  }
  depends_on = [module.talos]
}
