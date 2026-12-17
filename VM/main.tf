# Retrieve the list of nodes in the Proxmox cluster
data "proxmox_virtual_environment_nodes" "cluster" {}

# Deploy a virtual machine on the Proxmox cluster
resource "proxmox_virtual_environment_vm" "test_vm" {
  node_name  = data.proxmox_virtual_environment_nodes.cluster.names[0]
  vm_id      = 101
  name       = "test-vm"
  on_boot    = false
  boot_order = ["scsi0"]
  started    = true

  cpu {
    cores = 2
  }

  memory {
    dedicated = 2048
  }

  disk {
    datastore_id = "apps"Ÿ
    interface    = "scsi0"
    size         = 10

    # Debian installer from cloud image, optionally can use cdrom
    import_from = proxmox_download_file.debian.id
  }

  network_device {
    model  = "virtio"
    bridge = "vmbr0"
  }

  operating_system {
    type = "l26"
  }

  serial_device {}

  # cloud-init
  initialization {
    datastore_id = "apps"

    user_account {
      username = "skhomelab"
      keys = [
        trimspace(file(pathexpand("~/.ssh/id_ed25519.pub")))
      ]
    }

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }
  }

}

# For installing Debian from a cloud image
resource "proxmox_download_file" "debian" {
  node_name    = data.proxmox_virtual_environment_nodes.cluster.names[0]
  datastore_id = "local"
  content_type = "import"

  url       = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.qcow2"
  file_name = "debian-13-generic-amd64.qcow2"
}
