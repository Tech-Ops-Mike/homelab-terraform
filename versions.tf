terraform {
  required_version = ">= 1.5"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.127.0"
    }
  }
}

# Endpoint, API token and CA bundle come from environment variables in
# /etc/homelab-terraform/env on the automation LXC. No secrets in this repo.
provider "proxmox" {}
