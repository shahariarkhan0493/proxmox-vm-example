# Deploying Proxmox VMs using Terraform

This first stage creates VM 101 (`vm-test`) pve1.
The existing VM 100 is not imported into this Terraform state.
It will download Debian, import the Debian OS disk, configure your SSH login and DHCP, then start the VM.

We are using bpg/proxmox provider

## cloud-init

We are using Debian cloud image.

In the `disk` block, it is downloading the image and importing the OS disk

The `initialization` block within the vm resource defines cloud-init:
    - Creates skhomelab login.
    - Authorises your existing SSH public key.
    - Requests an IP address from the router using DHCP.

Check Debian installer disc in proxmox:
```sh
pvesm list local --content iso
```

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

terraform plan -var-file=variables.tfvars
```

The token is passed by environment, not stored in a `.tf` file.
These commands expect token ID `terraform@pve!provider`; change that prefix if you
used a different token name.

The first plan should show two resources to add: the image and VM 101, with no
updates or deletions. 

## Apply and verify

After reviewing the saved plan, from the same directory and shell:

```sh
terraform apply -var-file=variables.tfvars
```