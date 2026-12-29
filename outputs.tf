output "wazuh_ip" {
  description = "Address of the Wazuh VM"
  value       = split("/", var.ip_address)[0]
}

output "wazuh_vm_id" {
  description = "Proxmox VM ID"
  value       = proxmox_virtual_environment_vm.wazuh.vm_id
}
