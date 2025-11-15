vm_specs = {
    dev-vm1 = { cpu = 8, memory_mb = 16384 }
    dev-vm2 = { cpu = 8, memory_mb = 16384 }
    dev-vm3 = { cpu = 8, memory_mb = 16384 }
}

nics = [
  {
    network = "dev-first"
    ipv4 = {
      mode      = "static"
      base_cidr = "10.8.8.0/24"
      gateway   = "10.8.8.254"
    }
  },
  {
    network = "dev-second"
    ipv4 = {
      mode      = "static"
      base_cidr = "10.7.7.0/24"
    }
  },
  {
    network = "dev-third"
    ipv4 = {
      mode      = "static"
      base_cidr = "192.168.251.0/24"
    }
  }
]
