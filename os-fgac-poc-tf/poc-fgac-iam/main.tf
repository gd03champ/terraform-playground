provider "aws" {
  region = var.region
}

##################
# VPC
##################
resource "aws_vpc" "this" {
  cidr_block           = "10.1.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "poc-fgac-vpc" }
}

##################
# Subnets
##################

# Public subnet (for NAT)
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = "10.1.0.0/24"
  availability_zone       = "${var.region}a"
  map_public_ip_on_launch = true

  tags = { Name = "poc-fgac-public-subnet" }
}

# Private subnet (for OpenSearch + EC2)
resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.this.id
  cidr_block        = "10.1.1.0/24"
  availability_zone = "${var.region}a"

  tags = { Name = "poc-fgac-private-subnet" }
}

##################
# Internet + NAT
##################

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "poc-fgac-igw" }
}

resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "poc-fgac-nat-eip" }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id
  tags          = { Name = "poc-fgac-nat" }
}

##################
# Route tables
##################

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = { Name = "poc-fgac-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = { Name = "poc-fgac-private-rt" }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

##################
# Security Groups
##################

resource "aws_security_group" "opensearch" {
  name   = "opensearch-fgac-sg"
  vpc_id = aws_vpc.this.id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.1.0.0/16"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "ec2" {
  name   = "poc-fgac-ec2-sg"
  vpc_id = aws_vpc.this.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

##################
# IAM ROLES
##################

# --- Admin Role (Master User for FGAC)
resource "aws_iam_role" "opensearch_admin_role" {
  name = "poc-opensearch-admin-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { AWS = data.aws_caller_identity.current.account_id }
      Action = "sts:AssumeRole"
    }]
  })
}

# --- Client Role (EC2 Service Role)
resource "aws_iam_role" "opensearch_client_role" {
  name = "poc-opensearch-client-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action = "sts:AssumeRole"
    }]
  })
}

# Client role policy for OpenSearch HTTP
resource "aws_iam_role_policy" "client_opensearch_access" {
  role = aws_iam_role.opensearch_client_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "es:ESHttpGet",
        "es:ESHttpPost",
        "es:ESHttpPut",
        "es:ESHttpDelete",
        "es:ESHttpHead"
      ]
      Resource = "*"
    }]
  })
}

# Client role SSM
resource "aws_iam_role_policy_attachment" "client_ssm" {
  role       = aws_iam_role.opensearch_client_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "client_profile" {
  name = "poc-fgac-client-profile"
  role = aws_iam_role.opensearch_client_role.name
}

##################
# EC2 Client Instance
##################

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

resource "aws_instance" "client" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.ec2.id]
  iam_instance_profile   = aws_iam_instance_profile.client_profile.name

  tags = { Name = "poc-fgac-opensearch-client" }
}

##################
# OpenSearch Domain (FGAC + IAM)
##################

data "aws_caller_identity" "current" {}

resource "aws_opensearch_domain" "this" {
  domain_name    = "poc-fgac-domain"
  engine_version = "OpenSearch_2.11"

  cluster_config {
    instance_type  = "t3.small.search"
    instance_count = 1
  }

  ebs_options {
    ebs_enabled = true
    volume_size = 10
    volume_type = "gp3"
  }

  vpc_options {
    subnet_ids         = [aws_subnet.private.id]
    security_group_ids = [aws_security_group.opensearch.id]
  }

  encrypt_at_rest { enabled = true }
  node_to_node_encryption { enabled = true }
  domain_endpoint_options { enforce_https = true }

  access_policies = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { AWS = "*" }
      Action   = "es:ESHttp*"
      Resource = "arn:aws:es:${var.region}:${data.aws_caller_identity.current.account_id}:domain/poc-fgac-domain/*"
    }]
  })

  advanced_security_options {
    enabled                        = true
    internal_user_database_enabled = false

    master_user_options {
      master_user_arn = aws_iam_role.opensearch_admin_role.arn
    }
  }
}
