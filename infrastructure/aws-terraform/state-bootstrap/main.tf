# Shared one-time bootstrap configuration for the Terraform remote state bucket.
# Managed independently from per-environment staging/production stacks so applying
# one environment never overwrites another environment's or pre-existing lifecycle rules.
terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {}
}

provider "aws" {
  region = var.aws_region
}

resource "aws_s3_bucket_lifecycle_configuration" "tf_plan_expiration" {
  bucket = var.tf_state_bucket

  rule {
    id     = "expire-production-ephemeral-terraform-plans"
    status = "Enabled"

    filter {
      prefix = "runcyra/production/plans/"
    }

    expiration {
      days = 1
    }

    noncurrent_version_expiration {
      noncurrent_days = 1
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }

  rule {
    id     = "cleanup-production-plan-delete-markers"
    status = "Enabled"

    filter {
      prefix = "runcyra/production/plans/"
    }

    expiration {
      expired_object_delete_marker = true
    }
  }

  rule {
    id     = "expire-staging-ephemeral-terraform-plans"
    status = "Enabled"

    filter {
      prefix = "runcyra/staging/plans/"
    }

    expiration {
      days = 1
    }

    noncurrent_version_expiration {
      noncurrent_days = 1
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }

  rule {
    id     = "cleanup-staging-plan-delete-markers"
    status = "Enabled"

    filter {
      prefix = "runcyra/staging/plans/"
    }

    expiration {
      expired_object_delete_marker = true
    }
  }
}
