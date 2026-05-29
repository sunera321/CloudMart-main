module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = "cloudmart-cluster"
  cluster_version = "1.30"

  cluster_endpoint_public_access = true

  vpc_id                   = aws_vpc.main.id
  subnet_ids               = [aws_subnet.private_1.id, aws_subnet.private_2.id]
  control_plane_subnet_ids = [aws_subnet.public_1.id, aws_subnet.public_2.id]

  # EKS Managed Node Group(s)
  eks_managed_node_groups = {
    cloudmart_nodes = {
      min_size     = 1
      max_size     = 3
      desired_size = 2

      instance_types = ["t3.medium"]
      capacity_type  = "SPOT" # Spot instances are much cheaper for university projects!
    }
  }

  # Keep the original Terraform admin and add Chamika as an explicit EKS admin.
  enable_cluster_creator_admin_permissions = false

  access_entries = {
    cluster_creator = {
      principal_arn = "arn:aws:iam::834340105635:user/terraform-admin"

      policy_associations = {
        admin = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }

    chamika_admin = {
      principal_arn = "arn:aws:iam::834340105635:user/Chamika"

      policy_associations = {
        admin = {
          policy_arn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
          access_scope = {
            type = "cluster"
          }
        }
      }
    }
  }

  kms_key_administrators = [
    "arn:aws:iam::834340105635:user/Chamika",
  ]

  tags = {
    Environment = "dev"
    Terraform   = "true"
  }
}

output "cluster_name" {
  description = "Kubernetes Cluster Name"
  value       = module.eks.cluster_name
}
