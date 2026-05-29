# Terraform block specifies the settings and dependencies for this configuration
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  # Set the default region where AWS resources will be created
  region = "us-east-1"
}