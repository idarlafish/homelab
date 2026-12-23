resource "hcloud_volume" "booklore_books" {
  name     = "${var.name}-booklore-books"
  size     = 10
  location = var.location
}

resource "kubernetes_persistent_volume_v1" "booklore_books" {
  metadata {
    name = "pv-booklore-books"
  }
  spec {
    capacity                         = { storage = "${hcloud_volume.booklore_books.size}Gi" }
    access_modes                     = ["ReadWriteOnce"]
    persistent_volume_reclaim_policy = "Retain"
    storage_class_name               = "hcloud-volumes-encrypted"

    persistent_volume_source {
      csi {
        driver        = "csi.hetzner.cloud"
        volume_handle = hcloud_volume.booklore_books.id
        fs_type       = "ext4"
        # The storage class alone does not encrypt a static PV.
        node_publish_secret_ref {
          name      = "hcloud-csi-secret"
          namespace = "kube-system"
        }
      }
    }

    claim_ref {
      namespace = "booklore"
      name      = "booklore-books"
    }
  }
}

# Shared by Prometheus, Loki, Grafana and Gatus, each in its own subPath.
resource "hcloud_volume" "monitoring_data" {
  name     = "${var.name}-monitoring-data"
  size     = 10
  location = var.location
}

resource "kubernetes_persistent_volume_v1" "monitoring_data" {
  metadata {
    name = "pv-monitoring-data"
  }
  spec {
    capacity                         = { storage = "${hcloud_volume.monitoring_data.size}Gi" }
    access_modes                     = ["ReadWriteOnce"]
    persistent_volume_reclaim_policy = "Retain"
    storage_class_name               = "hcloud-volumes-encrypted"

    persistent_volume_source {
      csi {
        driver        = "csi.hetzner.cloud"
        volume_handle = hcloud_volume.monitoring_data.id
        fs_type       = "ext4"
        node_publish_secret_ref {
          name      = "hcloud-csi-secret"
          namespace = "kube-system"
        }
      }
    }

    claim_ref {
      namespace = "monitoring"
      name      = "data-prometheus-kube-prometheus-stack-prometheus-0"
    }
  }
}
