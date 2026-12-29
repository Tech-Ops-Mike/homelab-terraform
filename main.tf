# Wazuh SIEM: Terraform builds the VM, Ansible installs Wazuh on it.
resource "proxmox_virtual_environment_vm" "wazuh" {
  name        = "wazuh"
  description = "Wazuh SIEM. Managed by Terraform (homelab-terraform repo)."
  tags        = ["siem", "terraform"]

  node_name = var.node
  vm_id     = var.vm_id
  pool_id   = "terraform"

  on_boot         = true
  started         = true
  stop_on_destroy = true

  cpu {
    cores = var.cores
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = var.memory_mb
  }

  scsi_hardware = "virtio-scsi-single"

  # Ubuntu 24.04 cloud image: the newest Ubuntu that Wazuh supports.
  disk {
    datastore_id = var.disk_storage
    import_from  = "local:import/ubuntu-24.04-server-cloudimg-amd64.qcow2"
    interface    = "scsi0"
    size         = var.disk_gb
    discard      = "on"
    iothread     = true
    ssd          = true
  }

  network_device {
    bridge  = "vmbr0"
    vlan_id = var.vlan
  }

  operating_system {
    type = "l26"
  }

  # Ubuntu cloud images expect a serial console.
  serial_device {}

  # Installed by Ansible (wazuh-server.yml). When building a new VM from scratch, set
  # this to false for the first apply, because the cloud image does not include it.
  agent {
    enabled = true
  }

  initialization {
    datastore_id = var.disk_storage

    ip_config {
      ipv4 {
        address = var.ip_address
        gateway = var.gateway
      }
    }

    dns {
      servers = [var.gateway]
      domain  = "example.internal"
    }

    user_account {
      username = "ansible"
      keys     = [trimspace(file(var.ssh_public_key_file))]
    }
  }
}
