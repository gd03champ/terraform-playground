output "opensearch_domain_name" {
  description = "OpenSearch domain name"
  value       = aws_opensearch_domain.this.domain_name
}

output "opensearch_endpoint" {
  description = "OpenSearch HTTPS endpoint"
  value       = aws_opensearch_domain.this.endpoint
}

output "client_iam_role_arn" {
  description = "IAM role ARN used by the EC2 client"
  value       = aws_iam_role.opensearch_client_role.arn
}

output "vpc_id" {
  description = "VPC ID used for the POC"
  value       = aws_vpc.this.id
}

output "admin_iam_role_arn" {
  description = "IAM role ARN used as OpenSearch master user"
  value       = aws_iam_role.opensearch_admin_role.arn
}


