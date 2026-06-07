# CloudMart Team Member Plans

This document breaks the CloudMart project into five beginner-friendly roles. Each member has a separate, detailed plan in its own file.

## Separate Member Files
- [Member 1: Frontend + User Flow](member1-frontend-plan.md)
- [Member 2: Product Service + Data Backend](member2-product-service-plan.md)
- [Member 3: Order Service + Event Publishing](member3-order-service-plan.md)
- [Member 4: User Service + Authentication](member4-user-service-plan.md)
- [Member 5: Notification Service + Deployment / Infra](member5-notification-and-infra-plan.md)
- [Documentation & Submission Guide](project-documents-and-submission.md)

---

## Member 1: Frontend + User Flow

### Goal
Build and polish the user-facing React app, connect it to backend services, and validate the full shopping flow.

### Primary Files
- `services/frontend/package.json`
- `services/frontend/src/`
- `services/frontend/public/index.html`
- `services/frontend/nginx.conf`
- `services/frontend/Dockerfile`

### Beginner Learning Steps
1. Learn basic React concepts: components, state, props.
2. Review the existing `src/App.js` and `src/index.js`.
3. Learn how Docker builds frontend apps: inspect `Dockerfile`.
4. Learn how Nginx serves React apps and handles redirects.
5. Learn how the frontend calls backend APIs using `fetch` or `axios`.

### Tasks
- Review the current frontend UI and identify missing pieces.
- Confirm the app can display products, cart, checkout, and orders.
- Connect product listing pages to `product-service` API.
- Connect login/register flows to `user-service` API.
- Connect checkout/cart submission to `order-service` API.
- Test and fix CORS or proxy issues.
- Update Nginx config if needed for routing.
- Build and run the Docker image locally using `docker build` and `docker run`.
- Document frontend local run instructions and known issues.

### Deliverables
- Working frontend UI flows for browsing, cart, login, and checkout.
- Local Docker image build that serves the frontend.
- README section describing how to start the frontend and verify functionality.
- A short demo script with commands to show the frontend working end to end.

### Helpful Notes
- Use `npm install` inside `services/frontend` before running the app.
- `docker compose up --build` can run all services together.
- If any backend endpoint changes, update the frontend API URLs.

---

## Member 2: Product Service + Data Backend

### Goal
Own product catalog functionality, add a cloud datastore adapter, and ensure product APIs work correctly.

### Primary Files
- `services/product-service/app.py`
- `services/product-service/requirements.txt`
- `services/product-service/Dockerfile`

### Beginner Learning Steps
1. Learn the basics of Python and Flask.
2. Learn how Flask defines routes and returns JSON.
3. Read the existing `app.py` to understand product routes.
4. Learn how HTTP methods work: GET, POST, PUT, DELETE.
5. Learn the concept of a data adapter and in-memory storage.

### Tasks
- Review the product API endpoints and confirm they work locally.
- Add or improve validation for product input data.
- Test product search, categories, and stock management.
- Implement a cloud adapter for `STORE_BACKEND`, such as DynamoDB, Firestore, or CosmosDB.
- Add environment-variable support for the chosen backend.
- Test the product service with both `memory` and the cloud backend.
- Document how to switch backends with environment variables.

### Deliverables
- Working product service API with product listing and stock controls.
- Cloud backend adapter implementation with configuration instructions.
- Local and cloud-run instructions in README or docs.
- Example API calls for product CRUD and search.

### Helpful Notes
- Keep the existing in-memory mode working while adding the cloud option.
- Use `curl` or Postman to verify each endpoint.
- Make the service robust to bad requests by validating JSON payloads.

---

## Member 3: Order Service + Event Publishing

### Goal
Own the order creation flow, connect orders to products, and publish order events to a queue.

### Primary Files
- `services/order-service/src/index.js`
- `services/order-service/package.json`
- `services/order-service/Dockerfile`

### Beginner Learning Steps
1. Learn basic Node.js and Express.
2. Read the existing order-service code and understand routes.
3. Learn how to call another service from Node.js.
4. Learn the concept of message queues and event publishing.
5. Learn environment variable usage in Node.js.

### Tasks
- Review order routes and confirm local operation.
- Add validation for order creation and item quantities.
- Connect order creation to `product-service` for stock checks.
- Add a queue adapter for `QUEUE_BACKEND`, such as SQS, Pub/Sub, or Service Bus.
- Publish order-created events after successful order placement.
- Ensure proper error handling for failed queue or inventory checks.
- Document how to configure queue backend settings.

### Deliverables
- Working order service with correct order creation and event publishing.
- Cloud queue adapter implementation and configuration guide.
- Example order API commands and flow diagram.
- Proof that the order service can publish events consumed by notifications.

### Helpful Notes
- Keep the in-memory queue path working for local tests.
- Use simple JSON payloads when testing orders.
- Order events should include order ID, items, user ID, and status.

---

## Member 4: User Service + Authentication

### Goal
Own user registration, login, JWT authentication, and secure backend configuration.

### Primary Files
- `services/user-service/app.py`
- `services/user-service/requirements.txt`
- `services/user-service/Dockerfile`

### Beginner Learning Steps
1. Learn Python Flask authentication basics.
2. Learn JWT concepts and how tokens work.
3. Learn secure password storage with bcrypt or hashing.
4. Learn how to use environment variables for secrets.
5. Learn how a database connection works using `postgres` or another backend.

### Tasks
- Review registration and login endpoints.
- Verify JWT token issuance and validation.
- Add or improve password hashing and secure storage.
- Create a cloud database adapter for `DB_BACKEND`, preferably Postgres.
- Add configuration for DB host, port, name, user, and password.
- Secure secret handling with `JWT_SECRET` and database credentials.
- Document registration, login, and token usage.

### Deliverables
- Working user service with secure authentication.
- Cloud DB adapter and configuration instructions.
- Example commands for register/login and using tokens.
- Notes on how to keep secrets secret and avoid hardcoding them.

### Helpful Notes
- Never store plaintext passwords in the repository.
- Keep JWT secret configurable through environment variables.
- Test protected routes using an authorization header.

---

## Member 5: Notification Service + Deployment / Infra

### Goal
Own order notification delivery, Kubernetes deployment manifests, and CI/CD / monitoring support.

### Primary Files
- `services/notification-service/src/index.js`
- `services/notification-service/package.json`
- `services/notification-service/Dockerfile`
- `k8s/namespace.yaml`
- `k8s/*.yaml`

### Beginner Learning Steps
1. Learn how the notification service consumes events.
2. Learn Kubernetes basics: Deployment, Service, ConfigMap, Secret, Ingress.
3. Learn Docker images and container registry concepts.
4. Learn simple monitoring ideas: health check, logs, alerts.
5. Learn how CI/CD pipelines automate builds and deploys.

### Tasks
- Review notification service code and confirm it receives order events.
- Build or improve cloud email backend adapter: `console`, `ses`, or `sendgrid`.
- Verify notifications can run locally with the in-memory queue.
- Review or create Kubernetes manifests in `k8s/` for all services.
- Add ConfigMap and Secret use for environment values.
- Add a network policy placeholder if required by assignment.
- Create a deployment checklist: build, push, deploy, test.
- Add monitoring guidance for health endpoints and logs.

### Deliverables
- Working notification service with event consumption and email logic.
- Completed Kubernetes manifests for all services.
- Deployment instructions for local and cluster environments.
- CI/CD / deploy checklist and monitoring setup notes.

### Helpful Notes
- For Kubernetes, start with simple deployments and services first.
- Keep secrets out of version control; use Kubernetes Secrets.
- Use health endpoints for liveness/readiness checks.

---

## Shared Process and Review

### Common Steps for All Members
- Use Git branches for your assigned work.
- Write a short summary of what you changed and why.
- Pair with at least one other member for integration testing.
- Share progress in a group document or chat after each milestone.

### Suggested Milestones
1. Local service proof-of-concept for each role.
2. Cloud adapter integration for one backend per role.
3. Container build and local Docker Compose integration.
4. Kubernetes manifest deployment and smoke test.
5. Final end-to-end demo with frontend, backend, queue, and notification.

### Review Checklist
- Service runs locally and with Docker.
- APIs are documented with example commands.
- Environment configuration is clear and safe.
- Team dependencies are mapped and tested.
- All five services connect correctly in the final demo.
