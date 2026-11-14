# Retrieve the list of nodes in the Proxmox cluster
data "proxmox_virtual_environment_nodes" "cluster" {}

# Deploy a virtual machine on the Proxmox cluster
resource "proxmox_virtual_environment_vm" "test_vm" {
  node_name = data.proxmox_virtual_environment_nodes.cluster.names[0]
  vm_id     = 101
  name      = "test-vm"
  started   = false
  on_boot   = false

  cpu {
    cores = 2
  }

  memory {
    dedicated = 2048
  }

  disk {
    datastore_id = "apps"
    interface    = "scsi0"
    size         = 10
  }

  network_device {
    model  = "virtio"
    bridge = "vmbr0"
  }
}