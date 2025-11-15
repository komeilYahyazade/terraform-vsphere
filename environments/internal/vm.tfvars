vm_specs = {
    infra-git = { cpu = 8, memory_mb = 16384 , extra_disk_size_gb = 300 , template = "ubuntu24-template", nics=[ { network = "net-test2", ipv4 = { mode = "static", address = "10.9.90.10", prefix_length = "24", gateway = "10.9.90.254" } } ] }
}

vm_folder = "Service"