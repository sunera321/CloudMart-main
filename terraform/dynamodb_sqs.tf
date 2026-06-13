# Provide a random hash suffix for unique naming (some AWS resources require globally unique names)
resource "random_id" "suffix" {
  byte_length = 4
}

# DynamoDB Table for the product-service (NoSQL)
resource "aws_dynamodb_table" "products" {
  for_each     = toset(var.environments)
  name         = "cloudmart-products-${each.key}-${random_id.suffix.hex}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = {
    Name        = "cloudmart-products-${each.key}"
    Environment = each.key
  }
}

# SQS Queue for the order-service / notification-service
resource "aws_sqs_queue" "orders" {
  for_each                  = toset(var.environments)
  name                      = "cloudmart-orders-queue-${each.key}-${random_id.suffix.hex}"
  delay_seconds             = 0
  max_message_size          = 262144
  message_retention_seconds = 86400 # Keep messages for 1 day
  receive_wait_time_seconds = 10    # Enable long polling

  tags = {
    Name        = "cloudmart-orders-${each.key}"
    Environment = each.key
  }
}

# Output the created names so we can use them in the next steps!
output "dynamodb_table_names" {
  value = { for k, v in aws_dynamodb_table.products : k => v.name }
}

output "sqs_queue_urls" {
  value = { for k, v in aws_sqs_queue.orders : k => v.url }
}