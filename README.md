# Deploying Proxmox VMs using Terraform

This first stage creates VM 101 (`vm-test`) at 192.168.1.5 on pve1.
The existing VM 100 is not imported into this Terraform state.

We are using bpg/proxmox provider

VM configuration:
- 2 CPU cores
- 4096 MiB RAM  
- 40 GiB disk on `apps`
- VirtIO SCSI single controller
- I/O thread and VirtIO network adapter on `vmbr0` 

Debian 13 is installed from the official generic amd64 cloud image
The image is downloaded to `local` and imported into `apps` through the API.

## Initialise and review (in local machine)

```sh
cd ~/Repos/homelab/terraform/monitoring
terraform init
terraform fmt -check
terraform validate

read -rs 'terraform_token_secret?Paste Proxmox token secret: '
printf '\n'
[ENTER PROXMOX TOKEN SECRET]
export PROXMOX_VE_API_TOKEN="terraform@pve!provider=${terraform_token_secret}"
unset terraform_token_secret

terraform plan -out=vm.tfplan
```

The token is passed by environment, not stored in a `.tf` file.
These commands expect token ID `terraform@pve!provider`; change that prefix if you
used a different token name.

The first plan should show two resources to add: the image and VM 101, with no
updates or deletions. 

## Apply and verify

After reviewing the saved plan, from the same directory and shell:

```sh
terraform apply vm.tfplan
```