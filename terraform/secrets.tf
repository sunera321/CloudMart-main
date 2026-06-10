resource "aws_secretsmanager_secret" "user_db_secret" {
  name = "cloudmart/user-service/db-credentials-${random_id.suffix.hex}"
}

resource "aws_secretsmanager_secret_version" "user_db_secret_version" {
  secret_id = aws_secretsmanager_secret.user_db_secret.id
  secret_string = jsonencode({
    username = aws_db_instance.user_db.username
    password = aws_db_instance.user_db.password
    host     = split(":", aws_db_instance.user_db.endpoint)[0]
    port     = 5432
    dbname   = aws_db_instance.user_db.db_name
  })
}

output "user_db_secret_arn" {
  value = aws_secretsmanager_secret.user_db_secret.arn
}