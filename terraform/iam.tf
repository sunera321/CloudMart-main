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

# ---------------------------------------------------------------
# Order Service Role
# ---------------------------------------------------------------

resource "aws_iam_role" "order_service_role" {
  for_each = toset(var.environments)
  name     = "order-service-irsa-role-${each.key}"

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
            "${local.oidc_provider}:sub" = "system:serviceaccount:cloudmart-${each.key}:order-service-sa"
            "${local.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "order_service_sqs_policy" {
  for_each = toset(var.environments)
  name     = "order-service-sqs-policy-${each.key}"
  role     = aws_iam_role.order_service_role[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = [
          "sqs:SendMessage",
          "sqs:ReceiveMessage",
          "sqs:GetQueueUrl",
          "sqs:GetQueueAttributes"
        ]
        Resource = aws_sqs_queue.orders[each.key].arn
      }
    ]
  })
}

output "order_service_role_arns" {
  value = { for k, v in aws_iam_role.order_service_role : k => v.arn }
}

# ---------------------------------------------------------------
# Notification Service Role
# ---------------------------------------------------------------

resource "aws_iam_role" "notification_service_role" {
  for_each = toset(var.environments)
  name     = "notification-service-irsa-role-${each.key}"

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
            "${local.oidc_provider}:sub" = "system:serviceaccount:cloudmart-${each.key}:notification-service-sa"
            "${local.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "notification_service_policy" {
  for_each = toset(var.environments)
  name     = "notification-service-policy-${each.key}"
  role     = aws_iam_role.notification_service_role[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueUrl",
          "sqs:GetQueueAttributes"
        ]
        Resource = aws_sqs_queue.orders[each.key].arn
      },
      {
        Effect   = "Allow"
        Action   = [
          "ses:SendEmail",
          "ses:SendRawEmail"
        ]
        Resource = "*"
      }
    ]
  })
}

output "notification_service_role_arns" {
  value = { for k, v in aws_iam_role.notification_service_role : k => v.arn }
}
