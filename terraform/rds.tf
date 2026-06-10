# Create a DB Subnet Group using existing private subnets
resource "aws_db_subnet_group" "rds_subnet_group" {
  name       = "cloudmart-rds-subnet-group"
  subnet_ids = [aws_subnet.private_1.id, aws_subnet.private_2.id]

  tags = {
    Name        = "CloudMart DB Subnet Group"
    Environment = "dev"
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

# The Multi-AZ RDS PostgreSQL Instance
resource "aws_db_instance" "user_db" {
  identifier        = "cloudmart-user-db"
  engine            = "postgres"
  engine_version    = "15"
  instance_class    = "db.t3.micro"
  allocated_storage = 20
  db_name           = "cloudmart_users"
  username          = "dbadmin"
  password          = "TempPassword123!" # Will be managed by Secrets Manager

  # Enable Multi-AZ for High Availability
  multi_az = true

  db_subnet_group_name   = aws_db_subnet_group.rds_subnet_group.name
  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  skip_final_snapshot    = true
}

output "rds_endpoint" {
  value = aws_db_instance.user_db.endpoint
}