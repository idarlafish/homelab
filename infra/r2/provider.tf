terraform {
  required_version = ">= 1.11.0"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5"
    }
    sops = {
      source  = "carlpett/sops"
      version = "~> 1.4"
    }
  }
  backend "s3" {
    bucket                      = "fabler"
    key                         = "r2/terraform.tfstate"
    region                      = "auto"
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    use_path_style              = true
    use_lockfile                = true
  }

  encryption {
    key_provider "pbkdf2" "age" {
      passphrase = var.sops_age_key
    }
    method "aes_gcm" "age" {
      keys = key_provider.pbkdf2.age
    }
    state {
      method   = method.aes_gcm.age
      enforced = true
    }
    plan {
      method   = method.aes_gcm.age
      enforced = true
    }
  }
}

provider "cloudflare" {
  api_token = data.sops_file.secrets.data["cloudflare_api_token"]
}
