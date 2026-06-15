# velero.tf

# ---------------------------------------------------------------
# Data Sources
# ---------------------------------------------------------------
data "aws_caller_identity" "current" {}

locals {
  oidc_provider = module.eks.oidc_provider
}

# ---------------------------------------------------------------
# 1. S3 Bucket for Velero Backups

# ---------------------------------------------------------------
resource "random_id" "velero_bucket_suffix" {
  byte_length = 4
}

resource "aws_s3_bucket" "velero_backups" {
  bucket        = "cloudmart-velero-backups-${random_id.velero_bucket_suffix.hex}"
  force_destroy = true

  tags = {
    Name        = "cloudmart-velero-backups"
    Environment = "dev"
  }
}

# Block all public access on the backup bucket
resource "aws_s3_bucket_public_access_block" "velero_backups" {
  bucket                  = aws_s3_bucket.velero_backups.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ---------------------------------------------------------------
# 2. IAM Role for Velero (IRSA — IAM Roles for Service Accounts)
# ---------------------------------------------------------------
resource "aws_iam_role" "velero" {
  name = "velero-irsa-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/${local.oidc_provider}"
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            # Must match: namespace:serviceaccount-name
            "${local.oidc_provider}:sub" = "system:serviceaccount:velero:velero-server"
            "${local.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "velero-irsa-role"
    Environment = "dev"
  }
}

resource "aws_iam_role_policy" "velero" {
  name = "velero-s3-policy"
  role = aws_iam_role.velero.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Object-level permissions (read/write/delete backups)
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:PutObject",
          "s3:AbortMultipartUpload",
          "s3:ListMultipartUploadParts"
        ]
        Resource = "${aws_s3_bucket.velero_backups.arn}/*"
      },
      {
        # Bucket-level permission (list backups)
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = aws_s3_bucket.velero_backups.arn
      }
    ]
  })
}

# ---------------------------------------------------------------
# 3. Velero Helm Release
# ---------------------------------------------------------------
resource "helm_release" "velero" {
  name             = "velero"
  namespace        = "velero"
  create_namespace = true
  repository       = "https://vmware-tanzu.github.io/helm-charts"
  chart            = "velero"
  version          = "5.3.0"
  timeout          = 600

  # ---- FIX: disable the upgrade-crds pre-install job ----
  # bitnami/kubectl:1.30 tag does not exist; CRDs are handled by Helm natively
  set {
    name  = "upgradeCRDs"
    value = "false"
  }

  # ---- FIX: We are using IRSA, so do not try to create or mount a credentials secret ----
  set {
    name  = "credentials.useSecret"
    value = "false"
  }

  set {
    name  = "configuration.backupStorageLocation[0].name"
    value = "default"
  }
  set {
    name  = "configuration.backupStorageLocation[0].provider"
    value = "aws"
  }
  set {
    name  = "configuration.backupStorageLocation[0].bucket"
    value = aws_s3_bucket.velero_backups.bucket
  }
  set {
    name  = "configuration.backupStorageLocation[0].config.region"
    value = "us-east-1"
  }

  set {
    name  = "snapshotsEnabled"
    value = "false"
  }

  set {
    name  = "serviceAccount.server.annotations.eks\\.amazonaws\\.com/role-arn"
    value = aws_iam_role.velero.arn
  }

  # ---- Backup Schedule ----
  set {
    name  = "schedules.daily-cluster-backup.schedule"
    value = "0 3 * * *"
  }
  set {
    name  = "schedules.daily-cluster-backup.template.ttl"
    value = "168h"
  }

  set {
    name  = "initContainers[0].name"
    value = "velero-plugin-for-aws"
  }
  set {
    name  = "initContainers[0].image"
    value = "velero/velero-plugin-for-aws:v1.9.0"
  }
  set {
    name  = "initContainers[0].volumeMounts[0].mountPath"
    value = "/target"
  }
  set {
    name  = "initContainers[0].volumeMounts[0].name"
    value = "plugins"
  }

  depends_on = [
    aws_iam_role_policy.velero,
    aws_s3_bucket.velero_backups
  ]
}