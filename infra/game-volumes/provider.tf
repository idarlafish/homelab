terraform {
  required_version = ">= 1.11.0"

  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = ">= 1.60.1"
    }
    sops = {
      source  = "carlpett/sops"
      version = "~> 1.4"
    }
  }
  backend "s3" {
    bucket                      = "fabler"
    key                         = "game-volumes/terraform.tfstate"
    region                      = "auto"
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    use_path_style              = true
  }
}

provider "hcloud" {
  token = data.sops_file.secrets.data["hcloud_token"]
}
