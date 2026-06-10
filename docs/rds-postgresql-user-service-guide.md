# Setup Guide: Multi-AZ RDS PostgreSQL with IRSA for User Service

This guide provides step-by-step instructions to migrate the `user-service` from an in-memory datastore to a highly available, Multi-AZ Amazon RDS PostgreSQL database. Authentication is handled securely using AWS Secrets Manager and Per-Service IAM Identity (IRSA), eliminating the need to hardcode passwords in Kubernetes manifests.

---

## Step 1: Terraform Infrastructure Setup

Create the following files in your `terraform/` directory to provision the required AWS resources.

### 1.1 Create `terraform/rds.tf`
This file provisions the RDS Multi-AZ instance and its networking requirements.

```hcl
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
    description     = "PostgreSQL from VPC"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    cidr_blocks     = [aws_vpc.main.cidr_block]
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
  identifier             = "cloudmart-user-db"
  engine                 = "postgres"
  engine_version         = "15"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = "cloudmart_users"
  username               = "dbadmin"
  password               = "TempPassword123!" # Will be managed by Secrets Manager
  
  # Enable Multi-AZ for High Availability
  multi_az               = true

  db_subnet_group_name   = aws_db_subnet_group.rds_subnet_group.name
  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  skip_final_snapshot    = true
}

output "rds_endpoint" {
  value = aws_db_instance.user_db.endpoint
}
```

### 1.2 Create `terraform/secrets.tf`
This file stores the database credentials securely in AWS Secrets Manager.

```hcl
resource "aws_secretsmanager_secret" "user_db_secret" {
  name = "cloudmart/user-service/db-credentials-${random_id.suffix.hex}"
}

resource "aws_secretsmanager_secret_version" "user_db_secret_version" {
  secret_id     = aws_secretsmanager_secret.user_db_secret.id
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
```

### 1.3 Add IRSA Role in `terraform/iam.tf`
Create or update `iam.tf` to give the Kubernetes service account access to fetch the secret.

```hcl
resource "aws_iam_role" "user_service_role" {
  name = "user-service-irsa-role"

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
            "${local.oidc_provider}:sub" = "system:serviceaccount:default:user-service-sa"
            "${local.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "user_service_secrets_policy" {
  name = "user-service-secrets-policy"
  role = aws_iam_role.user_service_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "secretsmanager:GetSecretValue"
        Resource = aws_secretsmanager_secret.user_db_secret.arn
      }
    ]
  })
}

output "user_service_role_arn" {
  value = aws_iam_role.user_service_role.arn
}
```

*(Note: Ensure you have `locals { oidc_provider = trimprefix(...) }` defined, similar to your Velero configuration)*

---

## Step 2: Application Code Updates

Update the user-service to fetch the credentials and connect to the database.

### 2.1 Update `requirements.txt`
Uncomment or add the following lines in `services/user-service/requirements.txt`:
```text
psycopg2-binary==2.9.9
boto3==1.34.100
```

### 2.2 Update `app.py`
Replace the `PostgresUserStore` class in `services/user-service/app.py` with the following implementation:

```python
import boto3
import json
import psycopg2
from psycopg2.extras import RealDictCursor

class PostgresUserStore:
    def __init__(self):
        secret_id = os.environ.get("SECRET_ID")
        region_name = os.environ.get("AWS_REGION", "us-east-1")
        
        # 1. Fetch credentials from AWS Secrets Manager using IRSA identity
        session = boto3.session.Session()
        client = session.client(service_name='secretsmanager', region_name=region_name)
        
        try:
            get_secret_value_response = client.get_secret_value(SecretId=secret_id)
            secret = json.loads(get_secret_value_response['SecretString'])
        except Exception as e:
            logger.error(f"Failed to retrieve secret: {e}")
            raise e

        # 2. Establish connection to RDS
        try:
            self.conn = psycopg2.connect(
                host=secret['host'],
                port=secret['port'],
                dbname=secret['dbname'],
                user=secret['username'],
                password=secret['password']
            )
            self.conn.autocommit = True
            self._init_db()
            logger.info("Successfully connected to RDS PostgreSQL!")
        except Exception as e:
            logger.error(f"Failed to connect to DB: {e}")
            raise e

    def _init_db(self):
        with self.conn.cursor() as cur:
            cur.execute("""
                CREATE TABLE IF NOT EXISTS users (
                    id VARCHAR(255) PRIMARY KEY,
                    email VARCHAR(255) UNIQUE NOT NULL,
                    name VARCHAR(255) NOT NULL,
                    password_hash VARCHAR(255) NOT NULL,
                    role VARCHAR(50) DEFAULT 'customer',
                    address TEXT,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                )
            """)

    def find_by_email(self, email):
        with self.conn.cursor(cursor_factory=RealDictCursor) as cur:
            cur.execute("SELECT * FROM users WHERE email = %s", (email,))
            row = cur.fetchone()
            if row:
                row['passwordHash'] = row.pop('password_hash')
                row['createdAt'] = row.pop('created_at').isoformat() + "Z"
            return row

    def find_by_id(self, user_id):
        with self.conn.cursor(cursor_factory=RealDictCursor) as cur:
            cur.execute("SELECT * FROM users WHERE id = %s", (user_id,))
            row = cur.fetchone()
            if row:
                row['passwordHash'] = row.pop('password_hash')
                row['createdAt'] = row.pop('created_at').isoformat() + "Z"
            return row

    def create(self, user_data):
        with self.conn.cursor() as cur:
            cur.execute("""
                INSERT INTO users (id, email, name, password_hash, role, address)
                VALUES (%s, %s, %s, %s, %s, %s)
            """, (user_data['id'], user_data['email'], user_data['name'], 
                  user_data['passwordHash'], user_data['role'], user_data['address']))
        return user_data

    def update(self, user_id, data):
        # Allow updating specific fields
        updates = []
        values = []
        for key in ["name", "address", "email"]:
            if key in data:
                # Map camelCase to snake_case if necessary, here we assume direct match
                updates.append(f"{key} = %s")
                values.append(data[key])
        
        if not updates:
            return self.find_by_id(user_id)
            
        updates.append("updated_at = CURRENT_TIMESTAMP")
        values.append(user_id)
        
        query = f"UPDATE users SET {', '.join(updates)} WHERE id = %s"
        
        with self.conn.cursor() as cur:
            cur.execute(query, tuple(values))
            
        return self.find_by_id(user_id)
```

---

## Step 3: Kubernetes Deployment Updates

Update `k8s/user-service.yaml` to include the ServiceAccount and updated deployment variables.

```yaml
---
apiVersion: v1
kind: ServiceAccount
metadata:
  name: user-service-sa
  namespace: default
  annotations:
    # Replace with the actual ARN from the Terraform output
    eks.amazonaws.com/role-arn: arn:aws:iam::<ACCOUNT_ID>:role/user-service-irsa-role
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: user-service
  namespace: default
spec:
  replicas: 2
  selector:
    matchLabels:
      app: user-service
  template:
    metadata:
      labels:
        app: user-service
    spec:
      serviceAccountName: user-service-sa
      containers:
        - name: user-service
          image: <YOUR_ECR_REPO_URL>/cloudmart-user:latest
          env:
            - name: DB_BACKEND
              value: "postgres"
            - name: AWS_REGION
              value: "us-east-1"
            - name: SECRET_ID
              # Replace with the actual Secret ARN from the Terraform output
              value: "arn:aws:secretsmanager:us-east-1:<ACCOUNT_ID>:secret:cloudmart/user-service/db-credentials-xxxx"
          ports:
            - containerPort: 8003
```

---

## Step 4: Applying Changes

1. **Deploy Infrastructure:**
   ```bash
   cd terraform
   terraform init
   terraform apply -auto-approve
   ```
   *Note the `user_db_secret_arn` and `user_service_role_arn` outputs generated from this step.*

2. **Build and Push the User Service:**
   ```bash
   cd services/user-service
   docker build -t cloudmart-user .
   docker tag cloudmart-user:latest <ECR_URL>/cloudmart-user:latest
   docker push <ECR_URL>/cloudmart-user:latest
   ```

3. **Deploy to Kubernetes:**
   Update `k8s/user-service.yaml` with the ARNs you obtained in Step 1, then run:
   ```bash
   kubectl apply -f k8s/user-service.yaml
   ```

---

## Step 5: Demonstrating Automatic Failover

Because we deployed the database with `multi_az = true`, AWS created a synchronous standby replica in a different Availability Zone automatically. 

To demonstrate failover to your evaluator or team:
1. Log into the **AWS Management Console** and navigate to **RDS**.
2. Select your database instance (`cloudmart-user-db`).
3. Click the **Actions** dropdown menu and select **Reboot**.
4. Check the box labeled **Reboot With Failover?** and confirm.
5. In your terminal, continuously monitor your user service (e.g., repeatedly call the `/health` or login endpoint).
6. **Observation:** You will notice a brief interruption (typically 60-120 seconds) as AWS updates the underlying DNS record to point to the standby instance. After the failover completes, your application will seamlessly resume operating using the exact same connection credentials without any manual intervention.
