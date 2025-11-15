vm_specs = {
    stage-vm1 = { cpu = 8, memory_mb = 16384 }
    stage-vm2 = { cpu = 8, memory_mb = 16384 }
    stage-vm3 = { cpu = 8, memory_mb = 16384 }
}

vm_folder = "Lab/stage"

nics = [
  {
    network = "stage-first"
    ipv4 = {
      mode      = "static"
      base_cidr = "10.10.10.0/24"
      gateway   = "10.10.10.254"
    }
  },
  {
    network = "stage-second"
    ipv4 = {
      mode      = "static"
      base_cidr = "10.9.9.0/24"
    }
  },
  {
    network = "stage-third"
    ipv4 = {
      mode      = "static"
      base_cidr = "192.168.250.0/24"
    }
  }
]
