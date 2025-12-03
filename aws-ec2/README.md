# AWS EC2 Terraform Playground

This project is a Terraform playground designed to provision a secure AWS infrastructure with a private EC2 instance managed via AWS Systems Manager (SSM). It demonstrates best practices for network isolation, remote state management, and secure instance access without SSH keys.

## 🏗 Architecture

The infrastructure is deployed in the `us-east-2` (Ohio) region and consists of:

### Networking (`network.tf`)

- **VPC**: `my-terraform-vpc` (CIDR: `10.0.0.0/16`)
- **Subnets**:
  - **Public Subnet**: `10.0.2.0/24` (Contains NAT Gateway)
  - **Private Subnet**: `10.0.1.0/24` (Contains Application Server)
- **Gateways**:
  - **Internet Gateway**: Allows public subnet access to the internet.
  - **NAT Gateway**: Allows the private instance to access the internet (e.g., for updates) without being exposed to inbound traffic.
- **Route Tables**: Separate route tables for public (IGW) and private (NAT GW) subnets.

### Compute (`main.tf`)

- **EC2 Instance**: `t2.micro` running Ubuntu 24.04 LTS (Noble Numbat).
- **Security**:
  - Placed in the **Private Subnet**.
  - **Security Group**: Allows inbound HTTPS (443) and full outbound access.
  - **IAM Role**: Attached `AmazonSSMRoleForInstancesQuickSetup` to enable Session Manager access.
  - **No SSH Key**: Access is fully managed via AWS SSM.

### State Management (`s3-backend.tf`, `terraform.tf`)

- **S3 Bucket**: `gd-terraform-playground-state-2025` with versioning enabled.
- **Backend**: Configured to store Terraform state remotely in S3.

---

## 🚀 Getting Started

### Prerequisites

- [Terraform](https://www.terraform.io/downloads.html) installed (>= 1.14.0).
- [AWS CLI](https://aws.amazon.com/cli/) installed and configured with appropriate credentials.

### 1. The "Chicken and Egg" State Setup

This project uses an S3 bucket for remote state storage. However, Terraform cannot use the bucket to store its state before the bucket itself exists. We solve this with a 2-step process:

**Step 1: Create the S3 Bucket with Local State**

1. Ensure the `backend "s3"` block in `terraform.tf` is **commented out**.
2. Initialize and apply to create the bucket:
   ```bash
   terraform init
   terraform apply -target=aws_s3_bucket.my_tf_state -target=aws_s3_bucket_versioning.versioning
   ```

**Step 2: Migrate State to S3**

1. **Uncomment** the `backend "s3"` block in `terraform.tf`:
   ```hcl
   backend "s3" {
     bucket = "gd-terraform-playground-state-2025"
     key    = "playground/terraform.tfstate"
     region = "us-east-2"
   }
   ```
2. Re-initialize Terraform to migrate the local state to S3:
   ```bash
   terraform init -migrate-state
   ```
   Type `yes` when prompted.

### 2. Deploy Infrastructure

Once the backend is configured, deploy the rest of the infrastructure:

```bash
terraform plan
terraform apply
```

---

## 💻 Accessing the Instance

Since the instance is in a private subnet with no open SSH ports, use AWS Systems Manager (SSM) to connect:

1. Go to the **AWS Console > EC2 > Instances**.
2. Select `my-terraform-instance`.
3. Click **Connect**.
4. Select the **Session Manager** tab and click **Connect**.

Alternatively, via AWS CLI (requires Session Manager plugin):

```bash
aws ssm start-session --target <INSTANCE_ID>
```

---

## 🧹 Cleanup / Destroy

To tear down the infrastructure, follow the reverse process to ensure the state bucket is also deleted cleanly.

1. **Migrate State back to Local**:
   - Comment out the `backend "s3"` block in `terraform.tf`.
   - Run:
     ```bash
     terraform init -migrate-state
     ```
2. **Destroy Resources**:
   ```bash
   terraform destroy
   ```
   _Note: The S3 bucket will be destroyed along with other resources since it is managed by Terraform._
