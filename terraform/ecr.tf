# Create ECR Repositories for the 5 microservices
resource "aws_ecr_repository" "frontend" {
  name                 = "cloudmart-frontend"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
}

resource "aws_ecr_repository" "product" {
  name                 = "cloudmart-product"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
}

resource "aws_ecr_repository" "order" {
  name                 = "cloudmart-order"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
}

resource "aws_ecr_repository" "user" {
  name                 = "cloudmart-user"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
}

resource "aws_ecr_repository" "notification" {
  name                 = "cloudmart-notification"
  image_tag_mutability = "MUTABLE"
  force_delete         = true
}

# Output the main registry URL (we will use this in Phase 3!)
output "ecr_registry_url" {
  value = split("/", aws_ecr_repository.frontend.repository_url)[0]
}