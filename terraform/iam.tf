resource "aws_iam_role" "user_service_role" {
  for_each = toset(var.environments)
  name     = "user-service-irsa-role-${each.key}"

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
            "${local.oidc_provider}:sub" = "system:serviceaccount:cloudmart-${each.key}:user-service-sa"
            "${local.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "user_service_secrets_policy" {
  for_each = toset(var.environments)
  name     = "user-service-secrets-policy-${each.key}"
  role     = aws_iam_role.user_service_role[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = aws_secretsmanager_secret.user_db_secret[each.key].arn
      }
    ]
  })
}

output "user_service_role_arns" {
  value = { for k, v in aws_iam_role.user_service_role : k => v.arn }
}


resource "aws_iam_role" "product_service_role" {
  for_each = toset(var.environments)
  name     = "product-service-irsa-role-${each.key}"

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
            "${local.oidc_provider}:sub" = "system:serviceaccount:cloudmart-${each.key}:product-service-sa"
            "${local.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "product_service_dynamodb_policy" {
  for_each = toset(var.environments)
  name     = "product-service-dynamodb-policy-${each.key}"
  role     = aws_iam_role.product_service_role[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = [
          "dynamodb:PutItem",
          "dynamodb:GetItem",
          "dynamodb:Scan",
          "dynamodb:Query",
          "dynamodb:UpdateItem",
          "dynamodb:DeleteItem"
        ]
        Resource = aws_dynamodb_table.products[each.key].arn
      }
    ]
  })
}

output "product_service_role_arns" {
  value = { for k, v in aws_iam_role.product_service_role : k => v.arn }
}
