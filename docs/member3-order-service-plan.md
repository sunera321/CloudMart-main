# Member 3: Order Service + Event Publishing

## Goal
Own order creation, connect orders to product stock checks, and publish order events to a queue.

## Primary Files
- `services/order-service/src/index.js`
- `services/order-service/package.json`
- `services/order-service/Dockerfile`

## Beginner Learning Steps
1. Learn basic Node.js and Express.
2. Read the existing order-service code and understand routes.
3. Learn how to call another service from Node.js.
4. Learn the concept of message queues and event publishing.
5. Learn how environment variables are used in Node.js.

## Tasks
- Review order routes and test the service locally.
- Add validation for order creation and item quantities.
- Connect order creation to `product-service` for stock validation.
- Add a queue adapter for `QUEUE_BACKEND`.
- Publish order-created events after successful order placement.
- Verify the order event format and work with Member 5 to confirm notification service consumption.
- Handle errors for failed queue delivery or inventory checks.
- Document queue backend configuration and usage, including `AWS_REGION`, queue URL, and credentials handling.
- Verify the queue adapter works with SQS in Kubernetes and local in-memory mode.

## Deliverables
- Working order service that creates orders and publishes events.
- Cloud queue adapter implementation with configuration guide.
- Example order API commands and flow documentation.
- Proof that notification service can consume order events.

## Helpful Notes
- Keep the local in-memory queue path working for development.
- Use simple JSON payloads for testing orders.
- Include order ID, items, user ID, and status in published events.
- Work with Member 2 to confirm product stock validation.
