terraform {
  required_version = ">= 1.16.0, < 2.0.0"

  required_providers {
    proxmox = {
      source = "bpg/proxmox"
      # Nov 2026 latest
      version = "~> 0.122.0"
    }
  }
}

provider "proxmox" {
  endpoint = var.endpoint
  api_token = var.api_token
  insecure = true
}