# Member 2: Product Service + Data Backend

## Goal
Own the product catalog service, add cloud datastore support, and ensure product APIs work correctly.

## Primary Files
- `services/product-service/app.py`
- `services/product-service/requirements.txt`
- `services/product-service/Dockerfile`

## Beginner Learning Steps
1. Learn the basics of Python and Flask.
2. Learn how Flask defines routes and returns JSON.
3. Read the existing `app.py` to understand product routes.
4. Learn how HTTP methods work: GET, POST, PUT, DELETE.
5. Learn the concept of a data adapter and in-memory storage.

## Tasks
- Review all product API endpoints in the service code.
- Run the product service locally and test each endpoint.
- Add or improve validation for product input data.
- Test product search, categories, and stock management.
- Implement a cloud store adapter for `STORE_BACKEND`.
- Add environment support for the chosen backend.
- Make sure the service works with both `memory` and cloud modes.
- Document how to switch backends using environment variables.

## Deliverables
- Working product API with product listing and stock control.
- Cloud backend adapter implementation with configuration notes.
- Documentation for running the product service locally and in cloud mode.
- Example API calls for product CRUD and search.

## Helpful Notes
- Preserve the in-memory mode while adding cloud support.
- Use `curl` or Postman to verify each endpoint.
- Validate JSON requests to handle bad input properly.
- Coordinate with Member 3 to ensure stock checks are consistent.
