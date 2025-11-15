variable "datacenter" { type = string }
variable "datastore" { type = string }
variable "template" { type = string }
variable "host_name" { type = string }
variable "resource_pool" { type = string }

variable "vm_name" {
  description = "Name of the VM, trailing digits may be used for IP auto-compute."
  type        = string
}

variable "vm_folder" {
  type        = string
  description = "The folder to place the VM in (relative to the datacenter VM folder)"
  default     = ""
}

variable "cpu" {
  description = "Number of vCPUs"
  type        = number
}

variable "memory_mb" {
  description = "Memory size in MiB"
  type        = number
}

variable "firmware" {
  description = "Firmware of the VM, must be efi or bios."
  type        = string
  validation {
    condition     = contains(["bios", "efi"], var.firmware)
    error_message = "firmware must be 'bios' or 'efi'."
  }
}

variable "efi_secure_boot" {
  description = "Whether to enable secure boot for VM or not."
  type        = bool
  default     = false
}

variable "extra_disk_size_gb" {
  description = "Size for the second disk in GB"
  type        = number
}

variable "extra_disk_thin" {
  description = "Thin-provision the extra disk"
  type        = bool
}

variable "dns_servers" {
  description = "DNS servers"
  type        = list(string)
  default     = ["8.8.8.8", "1.1.1.1"]
}

variable "ip_offset" {
  description = "Base offset added to trailing digits of vm_name when computing IPs from base_cidr"
  type        = number
  default     = 10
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

  validation {
    condition = alltrue([
      for nic in var.nics :
      contains(["static", "dhcp"], nic.ipv4.mode)
    ])
    error_message = "Each nic.ipv4.mode must be 'static' or 'dhcp'."
  }
}
