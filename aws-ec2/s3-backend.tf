# uncomment code only if you wanna do this mess :)




# this will be used by terraform to store and refer the state file
# project will intially use local backend and later move to s3 backend - solving the paradox of - how can terraform create it's memory resource if it needs it's memory resource to create it
# so forst remove s3 backend in terraform.tf file and create this resource first
# then update the terraform.tf file to use s3 backend that's created using local statefile
# terraform will automatically move the state file to s3 and make it source of truth

## creating the bucket for state storage
#resource "aws_s3_bucket" "my_tf_state" {
#  bucket = "gd-terraform-playground-state-2025"
#
#  tags = {
#    Name  = "my-terraform-state-bucket"
#    org   = "systemengg"
#    pod   = "devops"
#    owner = "GD"
#  }
#}
#
## enable versioning (Recommended for state files so you can roll back)
#resource "aws_s3_bucket_versioning" "versioning" {
#  bucket = aws_s3_bucket.my_tf_state.id
#  versioning_configuration {
#    status = "Enabled"
#  }
#}


# if this s3 needs to be deleted along with other infra as complete project nuke,
# first comment back s3 backend config in terraform.tf file and run `terraform init -migrate-state` to bring statefile management back to local
# then run `terraform destroy` to delete all resources
