variable "endpoint" {
  description = "Proxmox API endpoint"
  type        = string
}

variable "api_token" {
  description = "Full Proxmox API token: USER@REALM!TOKENID=SECRET."
  type        = string
  sensitive   = true
}