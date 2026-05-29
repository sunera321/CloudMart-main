"""
CloudMart Product Service
Manages product catalogue: CRUD operations, search, category filtering.

Data Store:
  - Default: In-memory dictionary (for local dev / Docker Compose)
  - Cloud:   Set STORE_BACKEND=dynamodb|firestore|cosmosdb via env var
             to use a managed NoSQL database (requires workload identity / credentials)
"""

import os
import uuid
import logging
from datetime import datetime
from flask import Flask, jsonify, request, abort

# ---------------------------------------------------------------------------
# App setup
# ---------------------------------------------------------------------------
app = Flask(__name__)
app.config["JSON_SORT_KEYS"] = False

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s",
)
logger = logging.getLogger("product-service")

# ---------------------------------------------------------------------------
# Data store abstraction
# ---------------------------------------------------------------------------

# Seed data
SEED_PRODUCTS = [
    {
        "id": "prod-001",
        "name": "Wireless Bluetooth Headphones",
        "description": "Premium noise-cancelling over-ear headphones with 30-hour battery life",
        "price": 79.99,
        "category": "electronics",
        "stock": 150,
        "imageUrl": "/images/headphones.jpg",
        "createdAt": "2025-01-15T10:00:00Z",
    },
    {
        "id": "prod-002",
        "name": "Organic Ceylon Tea (100 bags)",
        "description": "Premium hand-picked Ceylon black tea from Nuwara Eliya estates",
        "price": 12.99,
        "category": "food",
        "stock": 500,
        "imageUrl": "/images/ceylon-tea.jpg",
        "createdAt": "2025-01-15T10:00:00Z",
    },
    {
        "id": "prod-003",
        "name": "USB-C Laptop Stand",
        "description": "Adjustable aluminium stand with integrated USB-C hub (HDMI, USB 3.0, PD charging)",
        "price": 49.99,
        "category": "electronics",
        "stock": 75,
        "imageUrl": "/images/laptop-stand.jpg",
        "createdAt": "2025-01-15T10:00:00Z",
    },
    {
        "id": "prod-004",
        "name": "Handloom Cotton Sarong",
        "description": "Traditional Sri Lankan handloom sarong, 100% cotton, machine washable",
        "price": 24.99,
        "category": "clothing",
        "stock": 200,
        "imageUrl": "/images/sarong.jpg",
        "createdAt": "2025-01-15T10:00:00Z",
    },
    {
        "id": "prod-005",
        "name": "Mechanical Keyboard (TKL)",
        "description": "Tenkeyless mechanical keyboard with Cherry MX Brown switches, RGB backlight",
        "price": 89.99,
        "category": "electronics",
        "stock": 60,
        "imageUrl": "/images/keyboard.jpg",
        "createdAt": "2025-01-15T10:00:00Z",
    },
    {
        "id": "prod-006",
        "name": "Coconut Oil (Cold Pressed, 500ml)",
        "description": "Virgin cold-pressed coconut oil from Southern Province, Sri Lanka",
        "price": 8.99,
        "category": "food",
        "stock": 300,
        "imageUrl": "/images/coconut-oil.jpg",
        "createdAt": "2025-01-15T10:00:00Z",
    },
]


class InMemoryStore:
    """Simple in-memory product store for local development."""

    def __init__(self):
        self.products = {p["id"]: dict(p) for p in SEED_PRODUCTS}

    def get_all(self, category=None, search=None):
        results = list(self.products.values())
        if category:
            results = [p for p in results if p["category"] == category]
        if search:
            q = search.lower()
            results = [
                p
                for p in results
                if q in p["name"].lower() or q in p["description"].lower()
            ]
        return results

    def get_by_id(self, product_id):
        return self.products.get(product_id)

    def create(self, data):
        product_id = f"prod-{uuid.uuid4().hex[:6]}"
        product = {
            "id": product_id,
            "name": data["name"],
            "description": data.get("description", ""),
            "price": float(data["price"]),
            "category": data.get("category", "general"),
            "stock": int(data.get("stock", 0)),
            "imageUrl": data.get("imageUrl", ""),
            "createdAt": datetime.utcnow().isoformat() + "Z",
        }
        self.products[product_id] = product
        return product

    def update(self, product_id, data):
        if product_id not in self.products:
            return None
        product = self.products[product_id]
        for key in ["name", "description", "price", "category", "stock", "imageUrl"]:
            if key in data:
                product[key] = data[key]
        product["updatedAt"] = datetime.utcnow().isoformat() + "Z"
        return product

    def delete(self, product_id):
        return self.products.pop(product_id, None) is not None

    def check_stock(self, product_id, quantity):
        product = self.products.get(product_id)
        if not product:
            return False
        return product["stock"] >= quantity

    def decrement_stock(self, product_id, quantity):
        product = self.products.get(product_id)
        if product and product["stock"] >= quantity:
            product["stock"] -= quantity
            return True
        return False


# ---------------------------------------------------------------------------
# Cloud store adapters (students implement these for the assignment)
# ---------------------------------------------------------------------------

class DynamoDBStore:
    """
    AWS DynamoDB adapter.

    To use: set STORE_BACKEND=dynamodb and DYNAMODB_TABLE=<table-name>

    Students: implement each method using boto3.
    Requires IRSA / workload identity for credentials.
    """

    def __init__(self):
        # Import boto3 — AWS SDK for Python
        # This connects to your AWS DynamoDB table
        import boto3
        
        # Create a DynamoDB resource — this gives us a connection to DynamoDB
        # The region is read from AWS_REGION environment variable (or defaults to us-east-1)
        dynamodb = boto3.resource('dynamodb', region_name=os.environ.get('AWS_REGION', 'us-east-1'))
        
        # Get the table reference from environment variable DYNAMODB_TABLE
        # Your table name is: cloudmart-products-adb8ce79 (from Terraform)
        table_name = os.environ['DYNAMODB_TABLE']
        self.table = dynamodb.Table(table_name)
        
        # On startup, seed the table with default products if it's empty
        # This ensures the table has some products to show
        self._seed_products()
        
    def _seed_products(self):
        """
        Add seed products to DynamoDB if the table is empty.
        This is called once on startup.
        """
        # Check if table has any items — use get_item on first product
        response = self.table.get_item(Key={'id': 'prod-001'})
        
        # If 'Item' key exists in response, the product already exists, so skip seeding
        if 'Item' in response:
            logger.info("Products already exist in DynamoDB, skipping seed")
            return
        
        # If table is empty, add all seed products one by one
        logger.info("Seeding DynamoDB with initial products")
        for product in SEED_PRODUCTS:
            # Put item — this writes the product to the table
            # Each product has an 'id' field which is the primary key
            self.table.put_item(Item=product)

    def get_all(self, category=None, search=None):
        """
        Get all products, optionally filtered by category or search term.
        InMemoryStore uses dictionary.values(), but DynamoDB requires a table scan.
        """
        # Scan the entire table — returns all items
        # This is less efficient than a query (which uses indexes), but works for small tables
        response = self.table.scan()
        
        # Extract the 'Items' list from the response
        # response['Items'] contains all products from the table
        results = response.get('Items', [])
        
        # Filter by category if provided
        # Same logic as InMemoryStore: loop through products and keep only matching ones
        if category:
            results = [p for p in results if p.get('category') == category]
        
        # Filter by search term if provided
        # Check if search query (lowercased) appears in product name or description
        if search:
            q = search.lower()
            results = [
                p
                for p in results
                if q in p.get('name', '').lower() or q in p.get('description', '').lower()
            ]
        
        # Return the filtered list
        return results

    def get_by_id(self, product_id):
        """
        Get a single product by ID.
        InMemoryStore uses dictionary.get(), DynamoDB uses get_item().
        """
        # Get item from DynamoDB using the product ID as the primary key
        # Key parameter is always {'id': product_id} because 'id' is your partition key
        response = self.table.get_item(Key={'id': product_id})
        
        # The 'Item' key in response contains the product if it exists, or it's missing if not found
        # Return the product or None
        return response.get('Item')

    def create(self, data):
        """
        Create a new product.
        InMemoryStore adds to dictionary, DynamoDB uses put_item().
        """
        # Generate a unique product ID, same as InMemoryStore
        product_id = f"prod-{uuid.uuid4().hex[:6]}"
        
        # Build the product object with the same fields as InMemoryStore
        product = {
            'id': product_id,
            'name': data['name'],
            'description': data.get('description', ''),
            'price': float(data['price']),
            'category': data.get('category', 'general'),
            'stock': int(data.get('stock', 0)),
            'imageUrl': data.get('imageUrl', ''),
            'createdAt': datetime.utcnow().isoformat() + 'Z',
        }
        
        # Write the product to DynamoDB
        # put_item writes a new item or overwrites an existing one
        self.table.put_item(Item=product)
        
        # Return the created product (same as InMemoryStore)
        return product

    def update(self, product_id, data):
        """
        Update an existing product.
        InMemoryStore modifies the dictionary, DynamoDB uses update_item().
        """
        # Build the update expression — tells DynamoDB which fields to change
        # For example: SET #n = :n, #p = :p, updatedAt = :ua
        # The # prefix is used for attribute names (to avoid conflicts with reserved words)
        # The : prefix is used for values
        
        # First, check if the product exists
        product = self.get_by_id(product_id)
        if product is None:
            # Product not found, return None
            return None
        
        # Update only the fields that were provided in the request
        # Build a dict of {field_name: new_value} for fields that changed
        update_fields = {}
        for key in ['name', 'description', 'price', 'category', 'stock', 'imageUrl']:
            if key in data:
                update_fields[key] = data[key]
        
        # Add the updatedAt timestamp
        update_fields['updatedAt'] = datetime.utcnow().isoformat() + 'Z'
        
        # Build the SET clause for the update expression
        # Example: SET #n = :n, #p = :p, updatedAt = :ua
        set_clauses = []
        expression_attribute_names = {}
        expression_attribute_values = {}
        
        for key, value in update_fields.items():
            # For reserved words like 'price', use attribute names (#)
            expr_key = f'#{key}' if key in ['price', 'name', 'description'] else key
            expr_val = f':{key}'
            set_clauses.append(f'{expr_key} = {expr_val}')
            
            # Map the expression names and values
            if expr_key.startswith('#'):
                expression_attribute_names[expr_key] = key
            expression_attribute_values[expr_val] = value
        
        # Join all SET clauses with comma
        update_expression = 'SET ' + ', '.join(set_clauses)
        
        # Execute the update
        response = self.table.update_item(
            Key={'id': product_id},
            UpdateExpression=update_expression,
            ExpressionAttributeNames=expression_attribute_names if expression_attribute_names else None,
            ExpressionAttributeValues=expression_attribute_values,
            ReturnValues='ALL_NEW'  # Return the updated item
        )
        
        # Return the updated product
        return response.get('Attributes')

    def delete(self, product_id):
        """
        Delete a product by ID.
        InMemoryStore uses dict.pop(), DynamoDB uses delete_item().
        """
        # Try to delete the item from DynamoDB
        self.table.delete_item(Key={'id': product_id})
        
        # DynamoDB doesn't tell us if the item existed or not, so we return True
        # (In InMemoryStore, dict.pop() returns None if key doesn't exist)
        return True

    def check_stock(self, product_id, quantity):
        """
        Check if a product has enough stock.
        Same logic as InMemoryStore, but gets data from DynamoDB.
        """
        # Get the product from DynamoDB
        product = self.get_by_id(product_id)
        
        # If product doesn't exist, return False
        if not product:
            return False
        
        # Return True if stock is >= requested quantity
        return product.get('stock', 0) >= quantity

    def decrement_stock(self, product_id, quantity):
        """
        Reduce stock after an order.
        InMemoryStore modifies the dict, DynamoDB uses atomic update_item() with ADD.
        """
        # First check if product exists and has enough stock
        if not self.check_stock(product_id, quantity):
            return False
        
        # Use atomic operation to reduce stock
        # ADD operator in DynamoDB increments a number (use negative value to decrement)
        self.table.update_item(
            Key={'id': product_id},
            UpdateExpression='ADD stock :dec',  # ADD decrements if you use negative
            ExpressionAttributeValues={':dec': -quantity}  # Negative number = decrement
        )
        
        # Return True to indicate success
        return True
# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------


@app.route("/health")
def health():
    """Health check endpoint for Kubernetes liveness/readiness probes."""
    return jsonify({"status": "healthy", "service": "product-service"})


@app.route("/ready")
def ready():
    """Readiness check — verifies the store is accessible."""
    try:
        store.get_all()
        return jsonify({"status": "ready", "service": "product-service"})
    except Exception as e:
        return jsonify({"status": "not ready", "error": str(e)}), 503


@app.route("/products", methods=["GET"])
def list_products():
    """
    List all products.
    Query params: ?category=electronics  &search=headphone
    """
    category = request.args.get("category")
    search = request.args.get("search")
    products = store.get_all(category=category, search=search)
    return jsonify({"products": products, "count": len(products)})


@app.route("/products/<product_id>", methods=["GET"])
def get_product(product_id):
    """Get a single product by ID."""
    product = store.get_by_id(product_id)
    if not product:
        abort(404, description=f"Product {product_id} not found")
    return jsonify(product)


@app.route("/products", methods=["POST"])
def create_product():
    """Create a new product."""
    data = request.get_json()
    if not data or "name" not in data or "price" not in data:
        abort(400, description="Missing required fields: name, price")
    product = store.create(data)
    logger.info(f"Created product: {product['id']} — {product['name']}")
    return jsonify(product), 201


@app.route("/products/<product_id>", methods=["PUT"])
def update_product(product_id):
    """Update an existing product."""
    data = request.get_json()
    if not data:
        abort(400, description="Request body required")
    product = store.update(product_id, data)
    if not product:
        abort(404, description=f"Product {product_id} not found")
    logger.info(f"Updated product: {product_id}")
    return jsonify(product)


@app.route("/products/<product_id>", methods=["DELETE"])
def delete_product(product_id):
    """Delete a product."""
    if not store.delete(product_id):
        abort(404, description=f"Product {product_id} not found")
    logger.info(f"Deleted product: {product_id}")
    return jsonify({"message": f"Product {product_id} deleted"}), 200


@app.route("/products/<product_id>/stock", methods=["GET"])
def check_stock(product_id):
    """Check stock availability (called by order-service)."""
    product = store.get_by_id(product_id)
    if not product:
        abort(404, description=f"Product {product_id} not found")
    return jsonify(
        {"productId": product_id, "stock": product["stock"], "available": product["stock"] > 0}
    )


@app.route("/products/<product_id>/stock/decrement", methods=["POST"])
def decrement_stock(product_id):
    """Decrement stock after order placement (called by order-service)."""
    data = request.get_json() or {}
    quantity = int(data.get("quantity", 1))
    if not store.decrement_stock(product_id, quantity):
        abort(409, description=f"Insufficient stock for product {product_id}")
    logger.info(f"Decremented stock for {product_id} by {quantity}")
    return jsonify({"message": "Stock updated", "productId": product_id})


@app.route("/categories", methods=["GET"])
def list_categories():
    """List all unique product categories."""
    products = store.get_all()
    categories = sorted(set(p["category"] for p in products))
    return jsonify({"categories": categories})


# ---------------------------------------------------------------------------
# Error handlers
# ---------------------------------------------------------------------------


@app.errorhandler(400)
def bad_request(e):
    return jsonify({"error": "Bad Request", "message": str(e.description)}), 400


@app.errorhandler(404)
def not_found(e):
    return jsonify({"error": "Not Found", "message": str(e.description)}), 404


@app.errorhandler(409)
def conflict(e):
    return jsonify({"error": "Conflict", "message": str(e.description)}), 409


@app.errorhandler(500)
def internal_error(e):
    logger.error(f"Internal Server Error: {e}")
    return jsonify({"error": "Internal Server Error"}), 500


# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    port = int(os.environ.get("PORT", 8001))
    debug = os.environ.get("FLASK_DEBUG", "false").lower() == "true"
    logger.info(f"Starting product-service on port {port}")
    app.run(host="0.0.0.0", port=port, debug=debug)
