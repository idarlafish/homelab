locals {
  volumes = merge([
    for game, g in var.games : {
      for key, v in g.volumes : "${game}-${key}" => {
        claim     = v.claim
        size      = v.size
        namespace = coalesce(v.namespace, game)
        protected = g.protected
      }
    } if g.enabled
  ]...)
}

resource "hcloud_volume" "game" {
  for_each = local.volumes

  name     = "game-servers-${each.key}"
  size     = each.value.size
  location = "fsn1"

  # infra/game-servers finds volumes by these labels.
  labels = {
    cluster   = "game-servers"
    volume    = each.key
    namespace = each.value.namespace
    claim     = each.value.claim
  }

  delete_protection = each.value.protected
}
