# Setup commands

Everything run on 2026-12-26 before the code could work. **[host]** = Proxmox shell, **[108]** = automation LXC.

## 1. Free up space [host]

```bash
qm destroy 100 --purge       # delete the unused Windows Server VM and its disks
/usr/local/sbin/homelab-fstrim.sh   # trim every running LXC
qm guest exec 101 -- fstrim -av     # trim the Ubuntu VM
rm /var/lib/vz/template/iso/Windows_Server_2025.iso
pvesm status                 # check free space
```

Result: local-lvm went from 61% to 39% used.

## 2. Check the network [host]

```bash
pct config 108                       # automation LXC settings
ping -c1 -W1 192.0.2.40           # no reply = address looks free
grep -A8 vmbr0 /etc/network/interfaces   # confirm the bridge is VLAN-aware
```

## 3. Install Terraform [108]

```bash
apt-get update && apt-get install -y gnupg curl
curl -fsSL https://apt.releases.hashicorp.com/gpg | gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
gpg --no-default-keyring --keyring /usr/share/keyrings/hashicorp-archive-keyring.gpg --fingerprint
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com bookworm main" > /etc/apt/sources.list.d/hashicorp.list
apt-get update && apt-get install -y terraform
terraform version    # v1.17.3
```

**Problem hit:** the first run stopped because the key did not match the expected fingerprint. HashiCorp replaced its Linux signing key in September 2026. The new one was confirmed on https://www.hashicorp.com/en/trust/security before continuing:

```
D55C 0D1A C78A 8D81 26CB  631C FC9C A96A CA02 6560
```

## 4. Download the Ubuntu 24.04 cloud image [host]

```bash
B=https://cloud-images.ubuntu.com/releases/noble/release
I=ubuntu-24.04-server-cloudimg-amd64.img
S=$(curl -fsSL $B/SHA256SUMS | awk -v f="*$I" '$2==f{print $1}')
pvesh create /nodes/pve/storage/local/download-url --content import \
  --filename ubuntu-24.04-server-cloudimg-amd64.qcow2 --url $B/$I \
  --checksum $S --checksum-algorithm sha256
pvesm list local --content import
```

A cloud image is already installed, so there is no installer to click through. Proxmox rejects the file if the checksum is wrong.

## 5. Create a limited Proxmox login [host]

```bash
pveum pool add terraform --comment "VMs created by Terraform"
pveum role add TerraformVM --privs "VM.Allocate VM.Audit VM.Config.CDROM VM.Config.CPU VM.Config.Cloudinit VM.Config.Disk VM.Config.HWType VM.Config.Memory VM.Config.Network VM.Config.Options VM.PowerMgmt VM.GuestAgent.Audit Pool.Audit"
pveum user add terraform@pve --comment "Terraform on automation LXC 108"
pveum acl modify /pool/terraform --users terraform@pve --roles TerraformVM
pveum acl modify /storage/local-lvm --users terraform@pve --roles PVEDatastoreUser
pveum acl modify /storage/local --users terraform@pve --roles PVEAuditor
pveum acl modify /sdn/zones/localnetwork/vmbr0/10 --users terraform@pve --roles PVESDNUser
pveum user token add terraform@pve automation --privsep 0   # prints the secret once
```

- **Pool:** the VM permissions apply only inside the terraform pool, so existing guests are out of reach.
- **Network:** it can attach VMs to VLAN 10 only.
- **Token:** the secret went straight into a root-only file on LXC 108. It was never shown on screen.

## 6. Store the connection settings [108]

```bash
mkdir -p -m 700 /etc/homelab-terraform
# /etc/homelab-terraform/env (mode 600):
#   export PROXMOX_VE_ENDPOINT=https://pve:8006/
#   export PROXMOX_VE_API_TOKEN=<secret, not in Git>
#   export SSL_CERT_FILE=/etc/homelab-terraform/ca-bundle.pem
cat /etc/ssl/certs/ca-certificates.crt /etc/homelab-terraform/pve-root-ca.pem > /etc/homelab-terraform/ca-bundle.pem
echo "192.0.2.3 pve" >> /etc/hosts
```

pve-root-ca.pem was copied from /etc/pve/ on the host, so the Proxmox certificate is checked instead of ignored. The certificate lists the name pve but not 192.0.2.3, which is why the hosts entry is needed.

## 7. Prove the limits work [108]

```bash
. /etc/homelab-terraform/env
A="Authorization: PVEAPIToken=$PROXMOX_VE_API_TOKEN"
curl -s --cacert $SSL_CERT_FILE -H "$A" "https://pve:8006/api2/json/cluster/resources?type=vm"
curl -s -o /dev/null -w "%{http_code}\n" --cacert $SSL_CERT_FILE -H "$A" https://pve:8006/api2/json/nodes/pve/qemu/101/config
```

Result: an empty VM list, and 403 (forbidden) for VM 101.

## 8. Check the code [108]

```bash
cd /opt/homelab-terraform
terraform fmt -check   # formatting
terraform init         # download the Proxmox provider (bpg/proxmox 0.127.0)
terraform validate     # syntax
terraform plan         # preview
```

Result: Plan: 1 to add, 0 to change, 0 to destroy. **Nothing had been created at this point.**

## 9. Connect the repo to Gitea [108]

```bash
ssh-keygen -t ed25519 -N "" -C "homelab-terraform@automation" -f /root/.ssh/gitea_homelab_terraform
cat /root/.ssh/gitea_homelab_terraform.pub   # public half, pasted into Gitea

# Added to /root/.ssh/config:
#   Host gitea-homelab-terraform
#       HostName git.example.internal
#       Port 2222
#       User git
#       IdentityFile /root/.ssh/gitea_homelab_terraform
#       IdentitiesOnly yes

cd /opt/homelab-terraform
git init -b main
git add -A && git commit -m "Terraform for the Wazuh VM, with setup notes"
git remote add origin gitea-homelab-terraform:Mike/homelab-terraform.git
git push -u origin main
```

In Gitea: created the private repo homelab-terraform, then Settings > Deploy Keys > Add SSH key, with write access enabled. The key works for this one repo only.

## 10. Create the VM [108]

```bash
cd /opt/homelab-terraform
. /etc/homelab-terraform/env
terraform plan -out=wazuh.tfplan
terraform apply wazuh.tfplan
```

**Problem hit:** the first apply failed with "403 Permission check failed (/vms/109, VM.Config.Options)". While a VM is being created it is not in the pool yet, so the pool permission does not cover it. Proxmox removed the half-made VM by itself. Fixed on the host by giving the same role on that one VM ID:

```bash
pveum acl modify /vms/109 --users terraform@pve --roles TerraformVM
```

Every new VM needs this line with its own ID before the first apply.

## 11. Install Wazuh with Ansible [108]

The playbooks are in the homelab-ansible repo.

```bash
cd /opt/ansible
ssh-keyscan -t ed25519 192.0.2.40 >> known_hosts
ansible wazuh -b -m ping
ansible-playbook wazuh-server.yml    # server, about 12 minutes
ansible-playbook wazuh-agents.yml    # agents on unifi, monitor, automation
```

**Problem hit:** downloads failed with "unexpected keyword argument 'cert_file'". ansible-core 2.14 on LXC 108 is too old for its get_url and uri modules to work on Python 3.12 (Ubuntu 24.04). The playbooks use curl instead.

## 12. Turn on the guest agent [108]

Ansible installed qemu-guest-agent, so agent.enabled was changed to true in main.tf and applied. Plan: 0 to add, 1 to change, 0 to destroy.
