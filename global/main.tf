module "vms" {
  source   = "../modules/vm"
  for_each = var.vm_specs

  vm_name            = each.key
  datacenter         = var.vsphere_datacenter
  vm_folder          = var.vm_folder
  host_name          = var.vsphere_host_name
  resource_pool      = var.vsphere_resource_pool
  datastore          = each.value.vsphere_datastore
  template           = each.value.vsphere_template
  cpu                = each.value.cpu
  memory_mb          = each.value.memory_mb
  firmware           = each.value.firmware
  efi_secure_boot    = each.value.efi_secure_boot
  extra_disk_size_gb = each.value.extra_disk_size_gb
  extra_disk_thin    = each.value.extra_disk_thin
  ip_offset          = 10
  nics = coalesce(each.value.nics, var.nics)
}

# module "solo_vm" {
#   source = "./modules/vm"
#
#   vm_name    = "solo-vm17"
#   datacenter = var.datacenter
#   datastore  = var.datastore
#   template   = var.template
#   host_name  = var.host_name
#
#   nics = [
#     {
#       network = "your_network"
#       ipv4 = {
#         mode          = "static"
#         address       = "10.10.10.12"
#         prefix_length = 24
#         gateway       = "10.10.10.254"
#       }
#     }
#   ]
# }
