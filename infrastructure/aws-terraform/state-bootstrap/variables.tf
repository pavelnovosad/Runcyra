variable "aws_region" {
  type        = string
  default     = "eu-west-1"
  description = "AWS region hosting the shared Terraform state bucket"
}

variable "tf_state_bucket" {
  type        = string
  description = "Shared Terraform state S3 bucket name"
}
