# 🧱 Terraform vSphere Environment Automation

This repository provides a **modular, environment-driven Terraform setup** for provisioning and managing **virtual machines (VMs)** in **VMware vSphere**.  
It delivers a clean structure for handling multiple environments (such as `dev`, `stage`, `internal`, `external`) with reusable modules, auto-discovered variable files, and a custom Bash orchestration script.

---

## 🚀 Features

### 🔹 Environment-Aware Infrastructure
- Organized under `terraform/environments/<env>` for strict separation.
- Each environment defines its own VM specifications via `vm.tfvars`.
- Shared `common/` directory holds core vSphere connection details.

### 🔹 Modular Terraform Design
- Reusable VM module under `terraform/modules/vm`.
- Automatic IP computation using `cidrhost()` and VM name numbering.
- Supports multiple NICs, DHCP/static addressing, per-NIC gateway overrides.
- Optional additional disks, EFI/Bios firmware selection, secure boot support.

### 🔹 Flexible IP Assignment (Manual + Auto-Computed)
This project supports **two methods of IP assignment** for VMs:

1. **Manual static IPs**  
   You can assign exact `address` and `prefix_length` values for each VM NIC.

2. **Automatic IP generation from a CIDR range**  
   Provide a `base_cidr` (e.g., `10.7.42.0/24`) for a group of VMs, and Terraform will automatically compute IPs based on:
   - the CIDR block  
   - the **numeric suffix of each VM name** (e.g., `vm1`, `vm2`, …)  
   - an optional `ip_offset`  

   This lets you assign an entire cluster of servers predictable IPs without manually configuring each one.

### 🔹 Custom Terraform Runner (`tf.sh`)
A convenient wrapper that manages Terraform operations without manual backend or var-file handling.

**Capabilities:**
- Auto-discovers all `.tfvars` in both `common/` and the selected environment.
- Automatically configures the HTTP remote backend.
- Supports:
  - `init`
  - `plan`
  - `apply`
  - `destroy`
- Allows pass-through args using `--`.

Example:
```bash
./tf.sh --env dev --address-base https://gitlab/api/... \
  --username gitlab --password $TOKEN \
  plan -- -lock-timeout=5m
```

## 📁 Repository Structure
```bash
terraform/
├── environments/
│   ├── common/
│   │   └── vsphere.tfvars
│   ├── dev/
│   │   └── vm.tfvars
│   ├── stage/
│   │   └── vm.tfvars
│   ├── internal/
│   │   └── vm.tfvars
│   └── external/
│       └── vm.tfvars
│
├── global/
│   ├── backend.tf
│   ├── main.tf
│   ├── providers.tf
│   └── variables.tf
│
├── modules/
│   └── vm/
│       ├── main.tf
│       └── variables.tf
│
└── tf.sh

terraform/
├── environments/
│ ├── common/
│ │ └── vsphere.tfvars
│ ├── dev/
│ │ └── vm.tfvars
│ ├── stage/
│ │ └── vm.tfvars
│ ├── internal/
│ │ └── vm.tfvars
│ └── external/
│ └── vm.tfvars
│
├── global/
│ ├── backend.tf
│ ├── main.tf
│ ├── providers.tf
│ └── variables.tf
│
├── modules/
│ └── vm/
│ ├── main.tf
│ └── variables.tf
│
└── tf.sh
```

## ⚙️ How It Works

### 1. Common Variables

Stored in `environments/common/vsphere.tfvars`. These define:

- vSphere server address  
- credentials  
- datacenter  
- host  
- resource pool  

---

### 2. Environment Variables

Each environment (`dev`, `stage`, `internal`, `external`) has its own `vm.tfvars` defining:

- VM CPU & memory 
- optional vm templates
- optional storage overrides  
- optional additional disks  
- NIC definitions  
- folder placement  

---

### 3. VM Module

The `terraform/modules/vm` module is responsible for:

- Cloning VMs from a vSphere template with values in vm_specification variable  
- Creating and attaching one or more network interfaces  
- Assigning IPs (manual or CIDR-based auto-compute)  
- Selecting a default gateway from the defined NICs  
- Injecting DNS servers into the guest customization  
- Creating an additional data disk if requested (if extra_disk_size_gb > 0) 

---

### 4. Global Logic

The `terraform/global` directory contains:

- `backend.tf` – HTTP backend definition (state storage handled via `tf.sh`)  
- `providers.tf` – vSphere provider configuration  
- `main.tf` – module instantiation for all VMs in `vm_specs`  
- `variables.tf` – all variables using by main.tf (vSphere connection, VM specs schema, global NIC schema, etc.)  

## 🧰 Usage

All commands are run from inside the `terraform/` directory using `tf.sh`.

---

### 1️⃣ Initialize an Environment

```bash
./tf.sh --env dev \
  --address-base https://gitlab/api/v4/projects/123/terraform/state \
  --username gitlab \ # can be anything
  --password $TOKEN \ # gitlab personal access token or project access token
  --plugin-dir /path/to/terraform/vsphere/plugin/dir \ # optional, if you dont have internet access
  init
```

### 2️⃣ Plan Infrastructure Changes

```bash
./tf.sh --env dev \
  --address-base https://gitlab/api/... \
  --username gitlab \
  --password $TOKEN \
  plan  -- -var 'vsphere_password=your_vsphere_password'
```

### 3️⃣ Apply Changes

```bash
./tf.sh --env dev \
  --address-base https://gitlab/api/... \
  --username gitlab \
  --password $TOKEN \
  apply -- -var 'vsphere_password=your_vsphere_password' -auto-approve
```

### 4️⃣ Destroy Environment

You can either remove the values in vm_specification variable and apply this like said above and it will destroy that environment or you can do like below:

```bash
./tf.sh --env dev \
  --address-base https://gitlab/api/... \
  --username gitlab \
  --password $TOKEN \
  destroy -- -var 'vsphere_password=your_vsphere_password'
```

### The script will:

- Validate required flags (`--env`, `--address-base`, `--username`, `--password`)
- Auto-detect all `*.tfvars` in `environments/common` and `environments/<env>`
- Automatically assemble Terraform backend settings (address, lock/unlock paths)
- Pass all discovered var-files to Terraform
- Forward additional arguments following `--` directly to Terraform

---

### 🔑 Notes About Authentication (`--username` and `--password`)

- **`--username` is not important for GitLab’s HTTP backend.**  
  GitLab **ignores the username**, so you may enter **any string you want** (e.g., `user`, `gitlab`, `terraform`, etc.).

- **`--password` MUST be a GitLab Personal Access Token or Project Access Token with `api` scope**.  
  This is the only credential GitLab validates for backend operations.

---

### 🧩 Backend Address Auto-Generation

You only specify the base backend URL via --address-base.

Example:
```
--address-base https://gitlab/api/v4/projects/123/terraform/state
```

The script automatically generates a full backend URL:
```
https://gitlab/api/v4/projects/123/terraform/state/<env>
```

So for:

--env dev → backend state stored under /state/dev

--env stage → backend state stored under /state/stage

No need to manually configure backend paths — the script handles it.

---

### 🔌 Using the --plugin-dir Flag

Terraform allows downloading providers into a local directory.
If you want to use pre-downloaded providers (for offline or air-gapped environments), pass:
```
--plugin-dir /path/to/plugins
```

This avoids network downloads during terraform init.

If omitted, Terraform uses its normal plugin download behavior.

## 🤝 Contributing

Contributions and improvements are welcome!

If you find this project useful, please ⭐ the repository!
