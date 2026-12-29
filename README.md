# homelab-terraform

Terraform code that builds new homelab VMs on Proxmox. First project: the Wazuh SIEM.

**Terraform** builds the VM. **Ansible** (homelab-ansible repo) configures it. **This repo** holds the code.

> IP addresses and domain names in this public copy are examples, not my real network.

## What it builds

| Setting | Value |
|---|---|
| VM | 109, wazuh |
| OS | Ubuntu 24.04 cloud image (newest Ubuntu that Wazuh supports) |
| CPU / RAM | 4 cores / 8 GB |
| Disk | 50 GB on local-lvm, thin, trim enabled |
| Network | VLAN 10 (MGMT), 192.0.2.40 |
| Login | user ansible, SSH key only |

## Files

| File | Purpose |
|---|---|
| versions.tf | Terraform and provider versions |
| variables.tf | Settings you are likely to change |
| main.tf | The VM |
| outputs.tf | IP and VM ID shown after a run |
| .terraform.lock.hcl | Exact provider version and checksums |
| docs/setup-commands.md | Every setup command, explained |

## How to use it

Run on the automation LXC (108):

```bash
cd /opt/homelab-terraform
. /etc/homelab-terraform/env     # loads the Proxmox address and token
terraform plan -out=wazuh.tfplan # preview, changes nothing
terraform apply wazuh.tfplan     # does exactly what the plan showed
```

**Read the plan before every apply.** "destroy" or "must be replaced" means the VM and its data would be deleted.

## Rules

- Never commit the token, state files or plan files. .gitignore blocks them.
- State lives only in /opt/homelab-terraform on LXC 108. The nightly LXC backup covers it.
- New VMs only. Existing guests are not managed here, and the token cannot touch them.

## Moving Wazuh to the SSD later

Change disk_storage in variables.tf, then run a plan and check that it says "update in-place" and not "replaced".
