variable "vsphere_user" {
  description = "vSphere username used to authenticate with the vSphere provider"
  type        = string
}

variable "vsphere_password" {
  description = "vSphere password used to authenticate with the vSphere provider"
  type        = string
  sensitive   = true
}

variable "vsphere_server" {
  description = "vSphere server hostname or IP address"
  type        = string
}

variable "vsphere_datacenter" {
  description = "Name of the vSphere datacenter where resources will be created"
  type        = string
}

variable "vsphere_resource_pool" {
  description = "Name of the vSphere resource pool to place the VMs in"
  type        = string
}

variable "vsphere_host_name" {
  description = "Name of the ESXi host system where VMs should be provisioned"
  type        = string
}

variable "vm_specs" {
  description = <<-EOT
    Map of VM name -> spec.
    cpu               : vCPU count
    memory_mb         : memory in MiB
    vsphere_datastore : optional name of the vSphere datastore
    vsphere_template  : optional name of the vSphere VM template
    nics              : optional list of NIC objects (if unset, defaults to global var.nics)
  EOT
  type = map(object({
    cpu                = number
    memory_mb          = number
    vsphere_datastore  = optional(string, "raid5")
    vsphere_template   = optional(string, "ubuntu22-template")
    extra_disk_size_gb = optional(number, 100)
    extra_disk_thin    = optional(bool, true)
    firmware           = optional(string, "efi")
    efi_secure_boot    = optional(bool, false)
    nics               = optional(list(object({
      network = string
      ipv4 = object({
        mode          = string
        address       = optional(string)
        prefix_length = optional(number)
        base_cidr     = optional(string)
        gateway       = optional(string)
        ip_offset     = optional(number)
      })
    })))
  }))
}

variable "vm_folder" {
  type        = string
  description = "The folder to place the VMs in (relative to the datacenter VM folder)"
  default     = ""
}

variable "nics" {
  description = "List of NICs. Each NIC supports static (explicit address+prefix) or computed (base_cidr) or DHCP."
  type = list(object({
    network = string
    ipv4 = object({
      mode          = string           # "static" or "dhcp"
      address       = optional(string) # required if static and no base_cidr
      prefix_length = optional(number) # required if static and address is provided
      base_cidr     = optional(string) # alternative to address/prefix; computes both
      gateway       = optional(string) # optional; only first non-null used as default gateway
      ip_offset     = optional(number) # optional override of module-level ip_offset per NIC
    })
  }))
  default = []
  validation {
    condition = alltrue([
      for nic in var.nics :
      contains(["static", "dhcp"], nic.ipv4.mode)
    ])
    error_message = "Each nic.ipv4.mode must be 'static' or 'dhcp'."
  }
}
