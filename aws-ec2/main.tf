# Configure the AWS Provider - Corresponds to provider declared and initialized in terraform.tf
# Account credentials are picked up from environment variables
provider "aws" {
  region = "us-east-2"
}

# Data is used to query cloud provider for information about other resources
# This can later be used in the resource configuration
data "aws_ami" "ubuntu" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  owners = ["099720109477"] # Canonical
}

# Getting aws managed ssm IAM role 
data "aws_iam_role" "ssm_role" {
  name = "AmazonSSMRoleForInstancesQuickSetup"
}

# creating security for ssm access - outbound full via nats and inbound allow only 80 and 443
resource "aws_security_group" "ssm_security_group" {
  name        = "ssm_security_group"
  description = "Security group for ssm access"
  vpc_id      = aws_vpc.tf_vpc.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Resource is used to create and manage cloud resources
resource "aws_instance" "app_server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.tf_private_subnet.id
  private_ip             = "10.0.1.10"
  iam_instance_profile   = data.aws_iam_role.ssm_role.name
  vpc_security_group_ids = [aws_security_group.ssm_security_group.id]

  tags = {
    Name  = "my-terraform-instance"
    org   = "systemengg"
    pod   = "devops"
    owner = "GD"
  }
}
