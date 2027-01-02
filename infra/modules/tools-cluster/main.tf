module "talos" {
  source  = "hcloud-k8s/kubernetes/hcloud"
  version = "6.6.0"

  hcloud_token = var.hcloud_token
  cluster_name = var.name

  cluster_kubeconfig_path  = "${path.root}/kubeconfig"
  cluster_talosconfig_path = "${path.root}/talosconfig"

  control_plane_nodepools = [
    {
      name     = "cp"
      type     = var.server_type
      location = var.location
      count    = 1
    }
  ]

  worker_nodepools = var.worker_nodepools

  # The module moves both off the control plane as soon as a worker exists.
  cluster_allow_scheduling_on_control_planes = true
  metrics_server_schedule_on_control_plane   = true

  talos_image_extensions = var.gvisor_enabled ? ["siderolabs/gvisor"] : []
  # gVisor needs user namespaces, which Talos turns off.
  worker_config_patches = var.gvisor_enabled ? [
    {
      apiVersion = "v1alpha1"
      kind       = "SysctlConfig"
      params     = { "user.max_user_namespaces" = "11255" }
    }
  ] : []
  # gVisor has its own network stack, where Cilium's socket shortcut for services does not work.
  cilium_socket_lb_host_namespace_only_enabled = var.gvisor_enabled

  cluster_delete_protection      = var.cluster_delete_protection
  cert_manager_enabled           = false
  longhorn_enabled               = false
  kube_api_load_balancer_enabled = false

  # Requests only: a memory limit here could take the network or storage down.
  cilium_helm_values = {
    resources = { requests = { memory = "256Mi" } }
    operator  = { resources = { requests = { memory = "64Mi" } } }
    envoy     = { resources = { requests = { memory = "32Mi" } } }
  }
  hcloud_csi_helm_values = {
    controller = { resources = {
      for c in ["csiAttacher", "csiResizer", "csiProvisioner", "livenessProbe", "hcloudCSIDriver"] :
      c => { requests = { memory = "20Mi" } }
    } }
    node = { resources = {
      for c in ["csiNodeDriverRegistrar", "livenessProbe", "hcloudCSIDriver"] :
      c => { requests = { memory = "20Mi" } }
    } }
  }

  packer_arm64_builder = { server_location = "fsn1" }
  packer_amd64_builder = { server_type = "cx23", server_location = "fsn1" }

  # Don't pin Hetzner firewall to operator's current IP — mTLS is the actual
  # auth, and the IP allowlist forced a re-apply on every VPN exit rotation.
  firewall_use_current_ipv4 = false
  firewall_kube_api_source  = ["0.0.0.0/0", "::/0"]
  firewall_talos_api_source = ["0.0.0.0/0", "::/0"]

  firewall_extra_rules = []
}

module "flux_bootstrap" {
  source  = "controlplaneio-fluxcd/flux-operator-bootstrap/kubernetes"
  version = "0.11.0"

  revision = var.bootstrap_revision

  depends_on = [module.talos]

  gitops_resources = {
    instance_yaml = var.flux_instance_yaml
    # The web page has no login until k8s/apps/flux-web configures it.
    operator_chart = {
      values_yaml = yamlencode({ web = { enabled = false } })
    }
  }

  managed_resources = {
    secrets_yaml = <<-YAML
      ---
      apiVersion: v1
      kind: Secret
      metadata:
        name: flux-system
        namespace: flux-system
      type: Opaque
      stringData:
        username: git
        password: ${var.github_token}
      ---
      apiVersion: v1
      kind: Secret
      metadata:
        name: sops-age
        namespace: flux-system
      type: Opaque
      stringData:
        age.agekey: ${var.sops_age_key}
    YAML
  }
}

resource "random_id" "tunnel_secret" {
  byte_length = 32
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "this" {
  account_id    = var.cloudflare_account_id
  name          = var.name
  config_src    = "cloudflare"
  tunnel_secret = random_id.tunnel_secret.b64_std
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "this" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id

  config = {
    ingress = concat(
      var.tunnel_routes,
      [{ service = "http_status:404" }],
    )
  }
}

locals {
  tunnel_dns_subdomains = distinct([
    for r in var.tunnel_routes :
    trimsuffix(r.hostname, ".${var.cloudflare_zone_name}")
  ])
}

resource "cloudflare_dns_record" "tunnel" {
  for_each = toset(local.tunnel_dns_subdomains)

  zone_id = var.cloudflare_zone_id
  name    = "${each.value}.${var.cloudflare_zone_name}"
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.this.id}.cfargotunnel.com"
  ttl     = 1
  proxied = true
}

resource "cloudflare_dns_record" "caa_issue_le" {
  count   = var.manage_zone_primitives ? 1 : 0
  zone_id = var.cloudflare_zone_id
  name    = var.cloudflare_zone_name
  type    = "CAA"
  ttl     = 3600
  data    = { flags = 0, tag = "issue", value = "letsencrypt.org" }
}

resource "cloudflare_dns_record" "caa_issuewild_le" {
  count   = var.manage_zone_primitives ? 1 : 0
  zone_id = var.cloudflare_zone_id
  name    = var.cloudflare_zone_name
  type    = "CAA"
  ttl     = 3600
  data    = { flags = 0, tag = "issuewild", value = "letsencrypt.org" }
}

resource "cloudflare_dns_record" "caa_issue_google" {
  count   = var.manage_zone_primitives ? 1 : 0
  zone_id = var.cloudflare_zone_id
  name    = var.cloudflare_zone_name
  type    = "CAA"
  ttl     = 3600
  data    = { flags = 0, tag = "issue", value = "pki.goog" }
}

resource "cloudflare_dns_record" "caa_issuewild_google" {
  count   = var.manage_zone_primitives ? 1 : 0
  zone_id = var.cloudflare_zone_id
  name    = var.cloudflare_zone_name
  type    = "CAA"
  ttl     = 3600
  data    = { flags = 0, tag = "issuewild", value = "pki.goog" }
}

resource "cloudflare_dns_record" "caa_iodef" {
  count   = var.manage_zone_primitives ? 1 : 0
  zone_id = var.cloudflare_zone_id
  name    = var.cloudflare_zone_name
  type    = "CAA"
  ttl     = 3600
  data    = { flags = 0, tag = "iodef", value = "mailto:idar.dev@pm.me" }
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "this" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

resource "kubernetes_namespace_v1" "cloudflared" {
  metadata {
    name = "cloudflared"
  }
  depends_on = [module.talos]
}

locals {
  r2_endpoint_url = "https://${var.cloudflare_account_id}.r2.cloudflarestorage.com"
}

# Surfaces cluster-derived values to Flux Kustomizations via postBuild substituteFrom.
resource "kubernetes_config_map_v1" "cluster_vars" {
  metadata {
    name      = "cluster-vars"
    namespace = "flux-system"
  }
  data = {
    POD_CIDR        = var.cluster_pod_cidr
    S3_ENDPOINT_URL = local.r2_endpoint_url
  }
  depends_on = [module.flux_bootstrap]
}

resource "kubernetes_secret_v1" "cloudflared_token" {
  metadata {
    name      = "cloudflared-token"
    namespace = kubernetes_namespace_v1.cloudflared.metadata[0].name
  }
  data = {
    token = data.cloudflare_zero_trust_tunnel_cloudflared_token.this.token
  }
  type = "Opaque"
}
