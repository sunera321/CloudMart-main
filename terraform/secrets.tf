# ---------------------------------------------------------------
# terraform/secrets.tf
# Bridges AWS Secrets Manager → Kubernetes via External Secrets Operator
# ---------------------------------------------------------------

# ---------------------------------------------------------------
# Step 1 — JWT Secret
# The jwt-secret does not exist in AWS yet. ESO will fail to sync
# if the upstream secret is absent, so we create it here first.
# ---------------------------------------------------------------
resource "aws_secretsmanager_secret" "jwt_secret" {
  name                    = "cloudmart/jwt-secret"
  description             = "JWT signing secret for CloudMart API authentication"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "jwt_secret_version" {
  secret_id = aws_secretsmanager_secret.jwt_secret.id
  secret_string = jsonencode({
    JWT_SECRET = var.jwt_secret_value
  })
}

output "jwt_secret_arn" {
  value     = aws_secretsmanager_secret.jwt_secret.arn
  sensitive = false
}

# ---------------------------------------------------------------
# Step 2 — IAM Role for External Secrets Operator (IRSA)
# ESO runs as a pod and needs AWS credentials to call
# secretsmanager:GetSecretValue. IRSA gives it short-lived tokens
# via the EKS OIDC provider — no static access keys required.
# ---------------------------------------------------------------
resource "aws_iam_role" "eso_role" {
  name = "cloudmart-eso-role"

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
            # ESO is installed in the 'external-secrets' namespace by default
            "${local.oidc_provider}:sub" = "system:serviceaccount:external-secrets:external-secrets"
            "${local.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "eso_secrets_policy" {
  name = "cloudmart-eso-secrets-policy"
  role = aws_iam_role.eso_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "secretsmanager:GetSecretValue"
        # Scoped to only CloudMart secrets — principle of least privilege
        Resource = "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:cloudmart/*"
      },
      {
        # ESO also needs DescribeSecret to check metadata (e.g. rotation status)
        Effect   = "Allow"
        Action   = "secretsmanager:DescribeSecret"
        Resource = "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:cloudmart/*"
      }
    ]
  })
}

output "eso_role_arn" {
  value = aws_iam_role.eso_role.arn
}

# ---------------------------------------------------------------
# Step 3 — Install External Secrets Operator via Helm
# ESO must be running before any ExternalSecret or
# ClusterSecretStore CRDs can be applied to the cluster.
# Pinned to a specific chart version for reproducibility.
# ---------------------------------------------------------------
resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = "0.9.13"
  namespace        = "external-secrets"
  create_namespace = true

  set {
    name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = aws_iam_role.eso_role.arn
  }

  # Ensure CRDs are fully registered before Terraform proceeds
  wait = true

  depends_on = [aws_iam_role.eso_role]
}
