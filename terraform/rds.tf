# Create a DB Subnet Group using existing private subnets
resource "aws_db_subnet_group" "rds_subnet_group" {
  name       = "cloudmart-rds-subnet-group"
  subnet_ids = [aws_subnet.private_1.id, aws_subnet.private_2.id]

  tags = {
    Name        = "CloudMart DB Subnet Group"
    Environment = var.environment
  }
}

# Security group for RDS to allow traffic from EKS nodes
resource "aws_security_group" "rds_sg" {
  name        = "cloudmart-rds-sg"
  description = "Allow PostgreSQL inbound traffic from EKS"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "PostgreSQL from VPC"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Parameter group to enforce SSL
resource "aws_db_parameter_group" "user_db_params" {
  name   = "cloudmart-postgres-params"
  family = "postgres15"

  parameter {
    name  = "rds.force_ssl"
    value = "1"
  }
}

# The Multi-AZ RDS PostgreSQL Instance
resource "aws_db_instance" "user_db" {
  for_each = toset(var.environments)

  identifier        = "cloudmart-user-db-${each.key}"
  engine            = "postgres"
  engine_version    = "15"
  instance_class    = "db.t3.micro"
  allocated_storage = 20
  db_name           = "cloudmart_users_${each.key}"
  username          = var.db_username
  password          = var.db_password

  # Security Features
  storage_encrypted    = true
  parameter_group_name = aws_db_parameter_group.user_db_params.name

  # Backup and Recovery
  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:30-sun:05:30"

  # Enable Multi-AZ for High Availability
  multi_az = true

  db_subnet_group_name   = aws_db_subnet_group.rds_subnet_group.name
  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  skip_final_snapshot    = true
}

# ---------------------------------------------------------------
# Secrets Manager
# ---------------------------------------------------------------

resource "aws_secretsmanager_secret" "user_db_secret" {
  for_each = toset(var.environments)
  name     = "cloudmart/user-service/${each.key}/db-credentials-${random_id.suffix.hex}"
}

resource "aws_secretsmanager_secret_version" "user_db_secret_version" {
  for_each  = toset(var.environments)
  secret_id = aws_secretsmanager_secret.user_db_secret[each.key].id
  secret_string = jsonencode({
    username = aws_db_instance.user_db[each.key].username
    password = aws_db_instance.user_db[each.key].password
    host     = split(":", aws_db_instance.user_db[each.key].endpoint)[0]
    port     = 5432
    dbname   = aws_db_instance.user_db[each.key].db_name
  })
}

output "rds_endpoints" {
  value = { for k, v in aws_db_instance.user_db : k => v.endpoint }
}

output "user_db_secret_arns" {
  value = { for k, v in aws_secretsmanager_secret.user_db_secret : k => v.arn }
}