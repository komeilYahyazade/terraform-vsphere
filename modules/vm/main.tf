data "vsphere_datacenter" "dc" {
  name = var.datacenter
}

data "vsphere_datastore" "ds" {
  name          = var.datastore
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_host" "host" {
  name          = var.host_name
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_resource_pool" "pool" {
  name          = var.resource_pool
  datacenter_id = data.vsphere_datacenter.dc.id
}

data "vsphere_virtual_machine" "template" {
  name          = var.template
  datacenter_id = data.vsphere_datacenter.dc.id
}

locals {
  vm_num = try(tonumber(regex("\\d+$", var.vm_name)), 0)

  nics_map = { for idx, nic in var.nics : tostring(idx) => nic }

  hostnum_by_nic = {
    for idx, nic in local.nics_map :
    idx => (
      try(nic.ipv4.ip_offset, null) != null
      ? nic.ipv4.ip_offset + local.vm_num
      : var.ip_offset + local.vm_num
    )
  }

  nic_effective = {
    for idx, nic in local.nics_map :
    idx => {
      mode = nic.ipv4.mode

      address = nic.ipv4.mode == "static" ? (
        try(nic.ipv4.address, null) != null
        ? nic.ipv4.address
        : try(cidrhost(nic.ipv4.base_cidr, local.hostnum_by_nic[idx]), null)
      ) : null

      prefix = nic.ipv4.mode == "static" ? (
        try(nic.ipv4.prefix_length, null) != null
        ? nic.ipv4.prefix_length
        : try(tonumber(split("/", nic.ipv4.base_cidr)[1]), null)
      ) : null

      gateway = try(nic.ipv4.gateway, null)
    }
  }

  static_nics = {
    for idx, eff in local.nic_effective :
    idx => eff if eff.mode == "static"
  }

  default_gateway = try(
    values({
      for idx, eff in local.nic_effective :
      idx => eff.gateway if try(eff.gateway, null) != null
    })[0],
    null
  )
}

data "vsphere_network" "nets" {
  for_each      = local.nics_map
  name          = each.value.network
  datacenter_id = data.vsphere_datacenter.dc.id
}

resource "vsphere_virtual_machine" "vm" {
  name                    = var.vm_name
  folder                  = var.vm_folder
  resource_pool_id        = data.vsphere_resource_pool.pool.id
  datastore_id            = data.vsphere_datastore.ds.id
  host_system_id          = data.vsphere_host.host.id
  firmware                = var.firmware
  efi_secure_boot_enabled = var.efi_secure_boot
  num_cpus                = var.cpu
  memory                  = var.memory_mb
  guest_id                = data.vsphere_virtual_machine.template.guest_id
  scsi_type               = data.vsphere_virtual_machine.template.scsi_type

  dynamic "network_interface" {
    for_each = local.nics_map
    iterator = nic
    content {
      network_id   = data.vsphere_network.nets[nic.key].id
      adapter_type = try(data.vsphere_virtual_machine.template.network_interface_types[0], "vmxnet3")
    }
  }

  disk {
    label            = "Hard disk 1"
    size             = data.vsphere_virtual_machine.template.disks[0].size
    eagerly_scrub    = false
    thin_provisioned = data.vsphere_virtual_machine.template.disks[0].thin_provisioned
    unit_number      = 0
  }

  dynamic "disk" {
    for_each = var.extra_disk_size_gb > 0 ? [1] : []
    content {
      label            = "Hard disk 2"
      size             = var.extra_disk_size_gb
      eagerly_scrub    = false
      thin_provisioned = var.extra_disk_thin
      unit_number      = 1
    }
  }

  wait_for_guest_ip_timeout   = 1200
  wait_for_guest_net_timeout  = 1200
  wait_for_guest_net_routable = false

  clone {
    template_uuid = data.vsphere_virtual_machine.template.id

    customize {
      linux_options {
        host_name = var.vm_name
        domain    = "local"
      }

      dynamic "network_interface" {
        for_each = local.static_nics
        iterator = snic
        content {
          ipv4_address = snic.value.address
          ipv4_netmask = snic.value.prefix
        }
      }

      ipv4_gateway    = local.default_gateway
      dns_server_list = var.dns_servers
    }
  }
}
