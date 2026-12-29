variable "node" {
  description = "Proxmox node that hosts the VM"
  type        = string
  default     = "pve"
}

variable "vm_id" {
  description = "Proxmox VM ID"
  type        = number
  default     = 109
}

variable "cores" {
  description = "vCPU cores"
  type        = number
  default     = 4
}

variable "memory_mb" {
  description = "RAM in MiB"
  type        = number
  default     = 8192
}

variable "disk_gb" {
  description = "System disk size in GiB. It can grow later but never shrink"
  type        = number
  default     = 50
}

variable "disk_storage" {
  description = "Where the VM disk lives. Change this after the SATA SSD is added"
  type        = string
  default     = "local-lvm"
}

variable "vlan" {
  description = "VLAN tag (10 = MGMT)"
  type        = number
  default     = 10
}

variable "ip_address" {
  description = "Static address with prefix"
  type        = string
  default     = "192.0.2.40/24"
}

variable "gateway" {
  description = "Default gateway and DNS server (OPNsense)"
  type        = string
  default     = "192.0.2.1"
}

variable "ssh_public_key_file" {
  description = "Public key allowed to log in, so Ansible can take over"
  type        = string
  default     = "/root/.ssh/ansible_ed25519.pub"
}
