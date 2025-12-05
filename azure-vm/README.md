# Azure VM Terraform Playground

This project is a Terraform playground for provisioning a basic Azure Virtual Machine infrastructure. It demonstrates fundamental Azure resource creation including networking, public IP, and compute resources using the AzureRM provider.

## 🏗 Architecture

The infrastructure is deployed in the `westus2` (West US 2) region and consists of:

### Resource Group (`main.tf`)

- **Resource Group**: `myTFResourceGroup` - Container for all Azure resources

### Networking (`main.tf`)

- **Virtual Network**: `myTFVirtualNetwork` (Address space: `10.0.0.0/16`)
- **Subnet**: `myTFSubnet` (CIDR: `10.0.2.0/24`)
- **Public IP**: `myTFPublicIP` - Dynamic allocation (used by the VM's network interface)
- **Network Interface**: `myTFNetworkInterface` - Attached to the subnet with dynamic private IP and public IP

### Compute (`main.tf`)

- **Virtual Machine**: `myTFVirtualMachine`
  - **VM Size**: `Standard_DS1_v2` (1 vCPU, 3.5 GB RAM)
  - **OS Image**: Ubuntu Server 18.04 LTS
  - **Storage**: Standard LRS managed disk for OS disk
  - **Networking**: Attached to the network interface with public IP access

---

## 🚀 Getting Started

### Prerequisites

- [Terraform](https://www.terraform.io/downloads.html) installed (>= 1.14.0)
- [Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli) installed and configured
- Azure subscription (Subscription ID: `xxx0000-xxx0-xxx0-xxx0-xxx000000000` is hardcoded in `main.tf`)

### Authentication

The provider is configured to use Azure CLI authentication. Ensure you're logged in:

```bash
az login
az account set --subscription "xxx0000-xxx0-xxx0-xxx0-xxx000000000"
```

### Deploy Infrastructure

1. **Initialize Terraform**:

   ```bash
   terraform init
   ```

2. **Review the Plan**:

   ```bash
   terraform plan
   ```

3. **Apply the Configuration**:
   ```bash
   terraform apply
   ```
   Type `yes` when prompted.

---

## ⚠️ Known Issues

### Public IP SKU Mismatch

The current configuration may fail with:

```
Error: static IP allocation must be used when creating Standard SKU public IP addresses
```

**Fix**: Change the `allocation_method` from `Dynamic` to `Static` in the `azurerm_public_ip` resource:

```hcl
resource "azurerm_public_ip" "public_ip" {
  name                = "myTFPublicIP"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"  # Changed from "Dynamic"
  sku                 = "Standard" # Explicitly set SKU
}
```

Alternatively, use `sku = "Basic"` to keep the dynamic allocation.

---

## 💻 Accessing the VM

Once deployed, you can:

1. **Find the Public IP**:

   ```bash
   az network public-ip show \
     --resource-group myTFResourceGroup \
     --name myTFPublicIP \
     --query ipAddress \
     --output tsv
   ```

2. **SSH Access**:

   > **Note**: The current configuration does NOT include SSH credentials (admin username/password or SSH keys). You'll need to add an `os_profile` block to enable SSH access:

   ```hcl
   os_profile {
     computer_name  = "hostname"
     admin_username = "azureuser"
     admin_password = "P@ssw0rd1234!" # Use SSH keys in production
   }

   os_profile_linux_config {
     disable_password_authentication = false
   }
   ```

---

## 🧹 Cleanup / Destroy

To tear down all resources:

```bash
terraform destroy
```

Type `yes` when prompted. This will delete:

- Virtual Machine
- Network Interface
- Public IP
- Subnet
- Virtual Network
- Resource Group

---

## 📝 Notes

- **Hardcoded Subscription ID**: The subscription ID is hardcoded in `main.tf`. For flexibility, consider moving it to a `variables.tf` file or using environment variables.
- **No OS Profile**: The VM resource currently lacks authentication configuration. You must add `os_profile` and `os_profile_linux_config` blocks to enable access.
- **Basic SKU**: The Public IP defaults to Standard SKU (inferred), which requires static allocation. Use Basic SKU for dynamic allocation.
- **Ubuntu 18.04 LTS**: This image is approaching end-of-life. Consider upgrading to Ubuntu 20.04 or 22.04 LTS.

---

## 🔗 Resources

- [Azure Provider Documentation](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [Azure Virtual Machine Resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_machine)
- [Azure VM Sizes](https://docs.microsoft.com/en-us/azure/virtual-machines/sizes)
