variable "games" {
  description = "World volumes per game. claim = PVC name (<template>-<sts>-0 for StatefulSets); namespace defaults to the game."
  type = map(object({
    enabled   = bool
    protected = optional(bool, true)
    volumes = map(object({
      claim     = string
      size      = number
      namespace = optional(string)
    }))
  }))

  default = {
    alchemy-factory = { enabled = false, volumes = { data = { claim = "data-alchemy-factory-0", size = 20 } } }
    core-keeper     = { enabled = false, volumes = { data = { claim = "core-keeper-data-core-keeper-0", size = 10 } } }
    dragonwilds     = { enabled = false, volumes = { data = { claim = "data-dragonwilds-0", size = 20 } } }
    enshrouded      = { enabled = true, volumes = { data = { claim = "enshrouded-data-enshrouded-0", size = 10 } } }
    foundry         = { enabled = false, volumes = { data = { claim = "foundry-saves-foundry-0", size = 10 } } }
    minecraft       = { enabled = false, volumes = { data = { claim = "minecraft-data-minecraft-0", size = 10 } } }
    necesse         = { enabled = false, volumes = { data = { claim = "necesse-data-necesse-0", size = 10 } } }
    palworld        = { enabled = false, volumes = { data = { claim = "datadir-palworld-0", size = 40 } } }
    soulmask        = { enabled = false, volumes = { data = { claim = "soulmask-data-soulmask-0", size = 15 } } }
    valheim         = { enabled = false, volumes = { data = { claim = "valheim-data-valheim-0", size = 10 } } }
    vrising         = { enabled = false, volumes = { data = { claim = "vrising-data-vrising-0", size = 10 } } }

    satisfactory = {
      enabled = false
      volumes = {
        config = { claim = "satisfactory-config-satisfactory-0", size = 10 } # Hetzner minimum
        data   = { claim = "satisfactory-data-satisfactory-0", size = 20 }
      }
    }

    # World claims are named by Funcom's operators from the FLS HostId and DUNE_WORLD_SUFFIX.
    dune-awakening = {
      enabled = false
      volumes = {
        depot    = { claim = "depot", size = 40 }
        registry = { claim = "registry", size = 25 }
        world    = { claim = "sh-47951649e36d38d0-zagrib-pvc", size = 10, namespace = "funcom-seabass-sh-47951649e36d38d0-zagrib" }
        db       = { claim = "sh-47951649e36d38d0-zagrib-db-pvc", size = 10, namespace = "funcom-seabass-sh-47951649e36d38d0-zagrib" }
      }
    }
  }
}

variable "sops_age_key" {
  description = "Age private key; encrypts the Tofu state"
  type        = string
  sensitive   = true
}
