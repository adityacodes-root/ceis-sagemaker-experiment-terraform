terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0, < 7.0"
    }
  }
}

variable "aws_region" {
  description = "AWS region used by the provider."
  type        = string
  default     = "ap-south-1"
}

variable "role_name" {
  description = "Name of the SageMaker execution role."
  type        = string
  default     = "ceis-lab2-sagemaker-execution"
}

variable "notebook_instance_name" {
  description = "Name of the SageMaker notebook instance."
  type        = string
  default     = "ceis-lab2-notebook"
}

variable "notebook_instance_type" {
  description = "Compute instance type for the SageMaker notebook."
  type        = string
  default     = "ml.t3.medium"
}

variable "notebook_volume_size_gb" {
  description = "EBS storage size for the SageMaker notebook, in GiB."
  type        = number
  default     = 5

  validation {
    condition     = var.notebook_volume_size_gb >= 5 && var.notebook_volume_size_gb <= 16384
    error_message = "Notebook storage must be between 5 and 16384 GiB."
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_partition" "current" {}

data "aws_caller_identity" "current" {}

resource "aws_iam_role" "sagemaker_execution" {
  name = var.role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "sagemaker.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "sagemaker_full_access" {
  role       = aws_iam_role.sagemaker_execution.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSageMakerFullAccess"
}

resource "aws_s3_bucket" "lab3" {
  bucket        = "ceis-lab3-${data.aws_caller_identity.current.account_id}-${var.aws_region}"
  force_destroy = true

  tags = {
    Lab = "Experiment-03"
  }
}

resource "aws_s3_bucket_public_access_block" "lab3" {
  bucket                  = aws_s3_bucket.lab3.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "lab3" {
  bucket = aws_s3_bucket.lab3.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_iam_role_policy" "lab3_s3_access" {
  name = "ceis-lab3-s3-access"
  role = aws_iam_role.sagemaker_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = aws_s3_bucket.lab3.arn
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "${aws_s3_bucket.lab3.arn}/*"
      }
    ]
  })
}

resource "aws_sagemaker_notebook_instance" "lab2" {
  name                   = var.notebook_instance_name
  instance_type          = var.notebook_instance_type
  role_arn               = aws_iam_role.sagemaker_execution.arn
  volume_size            = var.notebook_volume_size_gb
  direct_internet_access = "Enabled"

  tags = {
    Name = var.notebook_instance_name
    Lab  = "Experiment-02"
  }

  depends_on = [
    aws_iam_role_policy_attachment.sagemaker_full_access,
    aws_iam_role_policy.lab3_s3_access
  ]
}

output "sagemaker_execution_role_arn" {
  value = aws_iam_role.sagemaker_execution.arn
}

output "sagemaker_notebook_instance_name" {
  value = aws_sagemaker_notebook_instance.lab2.name
}

output "sagemaker_notebook_instance_url" {
  value = aws_sagemaker_notebook_instance.lab2.url
}

output "lab3_s3_bucket_name" {
  value = aws_s3_bucket.lab3.bucket
}
