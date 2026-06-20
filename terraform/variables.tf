variable "aws_region" {
  description = "The AWS region to deploy to"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "The environment name (e.g., dev, prod)"
  type        = string
  default     = "dev"
}

variable "environments" {
  description = "The target environments for application deployments"
  type        = list(string)
  default     = ["staging", "prod"]
}

variable "cluster_name" {
  description = "The name of the EKS cluster"
  type        = string
  default     = "cloudmart-cluster"
}

variable "cluster_version" {
  description = "The Kubernetes version for the EKS cluster"
  type        = string
  default     = "1.30"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "db_username" {
  description = "The master username for the RDS instance"
  type        = string
  default     = "dbadmin"
}

variable "db_password" {
  description = "The master password for the RDS instance"
  type        = string
  sensitive   = true
  default     = "TempPassword123!"
}

variable "jwt_secret_value" {
  description = "The JWT signing secret. Must be a strong random string (32+ chars). Never hard-code — pass via -var flag or CI/CD secrets."
  type        = string
  sensitive   = true
}
