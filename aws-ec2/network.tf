# This file is used to create network resources

# creating a vpc
resource "aws_vpc" "tf_vpc" {
  cidr_block = "10.0.0.0/16"
  tags = {
    Name  = "my-terraform-vpc"
    org   = "systemengg"
    pod   = "devops"
    owner = "GD"
  }
}

# creating a private subnet
resource "aws_subnet" "tf_private_subnet" {
  vpc_id            = aws_vpc.tf_vpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-2a"
  tags = {
    Name  = "my-terraform-private-subnet"
    org   = "systemengg"
    pod   = "devops"
    owner = "GD"
  }
}

# creating a public subnet
resource "aws_subnet" "tf_public_subnet" {
  vpc_id            = aws_vpc.tf_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-2a"
  tags = {
    Name  = "my-terraform-public-subnet"
    org   = "systemengg"
    pod   = "devops"
    owner = "GD"
  }
}


# creating internet gateway
resource "aws_internet_gateway" "tf_internet_gateway" {
  vpc_id = aws_vpc.tf_vpc.id
  tags = {
    Name  = "my-terraform-internet-gateway"
    org   = "systemengg"
    pod   = "devops"
    owner = "GD"
  }
}

# creating an eip for nat gateway
resource "aws_eip" "tf_eip" {
  domain = "vpc"
}

# creating a nat gateway in public subnet
resource "aws_nat_gateway" "tf_nat_gateway" {
  allocation_id = aws_eip.tf_eip.id
  subnet_id     = aws_subnet.tf_public_subnet.id
  tags = {
    Name  = "my-terraform-nat-gateway"
    org   = "systemengg"
    pod   = "devops"
    owner = "GD"
  }
}

# creating a private route table
resource "aws_route_table" "tf_private_route_table" {
  vpc_id = aws_vpc.tf_vpc.id
  tags = {
    Name  = "my-terraform-private-route-table"
    org   = "systemengg"
    pod   = "devops"
    owner = "GD"
  }
}

# creating a public route table
resource "aws_route_table" "tf_public_route_table" {
  vpc_id = aws_vpc.tf_vpc.id
  tags = {
    Name  = "my-terraform-public-route-table"
    org   = "systemengg"
    pod   = "devops"
    owner = "GD"
  }
}

# creating a route table association private subnet
resource "aws_route_table_association" "tf_private_route_table_association" {
  subnet_id      = aws_subnet.tf_private_subnet.id
  route_table_id = aws_route_table.tf_private_route_table.id
}

# creating a route table association public subnet
resource "aws_route_table_association" "tf_public_route_table_association" {
  subnet_id      = aws_subnet.tf_public_subnet.id
  route_table_id = aws_route_table.tf_public_route_table.id
}

# creating a route 
# public subnet -> internet gateway
resource "aws_route" "tf_route_public" {
  route_table_id         = aws_route_table.tf_public_route_table.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.tf_internet_gateway.id
}

# private subnet -> nat
resource "aws_route" "tf_route_private" {
  route_table_id         = aws_route_table.tf_private_route_table.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.tf_nat_gateway.id
}

