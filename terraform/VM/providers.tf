terraform {
  required_version = ">= 1.16.0, < 2.0.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      # Sep 2026 latest
      version = "= 0.114.0"
    }
  }
}
