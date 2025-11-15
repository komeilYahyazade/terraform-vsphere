vm_specs = {
    test1 = { cpu = 2, memory_mb = 1024 , extra_disk_size_gb = 50 , nics=[ { network = "net-test1", ipv4 = { mode = "static", address = "10.10.90.11", prefix_length = "24", gateway = "10.10.90.254" } } ] }
}

vm_folder = "Service"