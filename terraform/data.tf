# Provide a random hash suffix for unique naming (some AWS resources require globally unique names)
resource "random_id" "suffix" {
  byte_length = 4
}

# DynamoDB Table for the product-service (NoSQL)
resource "aws_dynamodb_table" "products" {
  name           = "cloudmart-products-${random_id.suffix.hex}"
  billing_mode   = "PAY_PER_REQUEST" 
  hash_key       = "id"

  attribute {
    name = "id"
    type = "S"
  }
  
  point_in_time_recovery {
    enabled = true
  }

  tags = {
    Name        = "cloudmart-products"
    Environment = "dev"
  }
}

# SQS Queue for the order-service / notification-service
resource "aws_sqs_queue" "orders" {
  name                      = "cloudmart-orders-queue-${random_id.suffix.hex}"
  delay_seconds             = 0
  max_message_size          = 262144
  message_retention_seconds = 86400 # Keep messages for 1 day
  receive_wait_time_seconds = 10    # Enable long polling

  tags = {
    Name        = "cloudmart-orders"
    Environment = "dev"
  }
}

# Output the created names so we can use them in the next steps!
output "dynamodb_table_name" {
  value = aws_dynamodb_table.products.name
}

output "sqs_queue_url" {
  value = aws_sqs_queue.orders.url
}