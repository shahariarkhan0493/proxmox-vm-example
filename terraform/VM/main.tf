provider "proxmox" {
    endpoint = var.endpoint
    api_token_id = var.token_id
    api_token_secret = var.token_secret
}