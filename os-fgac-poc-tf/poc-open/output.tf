output "opensearch_domain_name" {
  description = "OpenSearch domain name"
  value       = aws_opensearch_domain.this.domain_name
}

output "opensearch_endpoint" {
  description = "OpenSearch HTTPS endpoint"
  value       = aws_opensearch_domain.this.endpoint
}

output "vpc_id" {
  description = "VPC ID used for the POC"
  value       = aws_vpc.this.id
}

output "subnet_id" {
  description = "Private subnet ID"
  value       = aws_subnet.private.id
}

output "ec2_instance_id" {
  description = "EC2 instance ID used to test OpenSearch access"
  value       = aws_instance.client.id
}

output "ec2_private_ip" {
  description = "Private IP of EC2 client"
  value       = aws_instance.client.private_ip
}
