import os
import json
import boto3
import psycopg2
import bcrypt

# Seed data — password for all seed users is "password123"
_hashed_pw = bcrypt.hashpw(b"password123", bcrypt.gensalt()).decode("utf-8")

SEED_USERS = [
    {
        "id": "user-001",
        "email": "alice@cloudmart.example",
        "name": "Alice Fernando",
        "password_hash": _hashed_pw,
        "role": "customer",
        "address": "42 Galle Road, Colombo 03, Sri Lanka",
    },
    {
        "id": "user-002",
        "email": "bob@cloudmart.example",
        "name": "Bob Perera",
        "password_hash": _hashed_pw,
        "role": "customer",
        "address": "15 Kandy Road, Peradeniya, Sri Lanka",
    },
    {
        "id": "user-admin",
        "email": "admin@cloudmart.example",
        "name": "CloudMart Admin",
        "password_hash": _hashed_pw,
        "role": "admin",
        "address": "",
    },
]

def get_secret():
    secret_id = os.environ.get("SECRET_ID")
    region_name = os.environ.get("AWS_REGION", "us-east-1")
    
    if not secret_id:
        raise ValueError("SECRET_ID environment variable is missing.")

    session = boto3.session.Session()
    client = session.client(service_name='secretsmanager', region_name=region_name)
    
    try:
        response = client.get_secret_value(SecretId=secret_id)
        return json.loads(response['SecretString'])
    except Exception as e:
        print(f"Failed to retrieve secret: {e}")
        raise e

def seed_db():
    print("Fetching secrets...")
    secret = get_secret()
    
    print(f"Connecting to database at {secret['host']}...")
    try:
        conn = psycopg2.connect(
            host=secret['host'],
            port=secret['port'],
            dbname=secret['dbname'],
            user=secret['username'],
            password=secret['password']
        )
        conn.autocommit = True
    except Exception as e:
        print(f"Failed to connect to DB: {e}")
        raise e

    print("Seeding database...")
    with conn.cursor() as cur:
        for user in SEED_USERS:
            try:
                cur.execute("""
                    INSERT INTO users (id, email, name, password_hash, role, address)
                    VALUES (%s, %s, %s, %s, %s, %s)
                    ON CONFLICT (id) DO NOTHING
                """, (user['id'], user['email'], user['name'], 
                      user['password_hash'], user['role'], user['address']))
                print(f"Seeded user: {user['email']}")
            except Exception as e:
                print(f"Failed to seed user {user['email']}: {e}")
    
    conn.close()
    print("Database seeding complete!")

if __name__ == "__main__":
    seed_db()
