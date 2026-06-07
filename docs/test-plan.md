# CloudMart Test Plan

This test plan describes how to verify CloudMart end to end in both local and cluster environments.

## Goals

- Confirm each service runs correctly.
- Confirm the frontend can call backend services.
- Confirm order events flow from `order-service` to `notification-service`.
- Confirm AWS integrations work (DynamoDB, SQS, SES) when deployed.
- Confirm Kubernetes health, readiness, and service availability.

## Test categories

### 1. Service-level tests

#### Product service
- Start `product-service` locally or in Kubernetes.
- Call product endpoints:
  - `GET /products`
  - `GET /products/{id}`
  - `POST /products`
  - `PUT /products/{id}`
  - `DELETE /products/{id}`
- Verify product payload validation and successful JSON responses.

#### User service
- Start `user-service` locally or in Kubernetes.
- Test registration and login:
  - `POST /register`
  - `POST /login`
- Verify returned JWT token and protected route access.
- Confirm that bad credentials return a validation error.

#### Order service
- Start `order-service` locally or in Kubernetes.
- Place an order using a sample payload.
- Verify the order is created and the response includes order data.
- Confirm the queue publishing path is exercised.
- Test both local in-memory queue mode and SQS mode with `QUEUE_BACKEND=sqs`.

#### Notification service
- Start `notification-service` locally or in Kubernetes.
- Verify it receives order events from the queue.
- Confirm the email backend works in the selected mode (`ses` or `console`).
- Check logs for successful queue receive/delete and email send operations.

### 2. Integration tests

#### Full checkout flow
- Ensure services are running and accessible.
- In the frontend UI, browse products, add items to cart, register/login, and complete checkout.
- Observe that the order reaches `order-service`.
- Verify `notification-service` consumes the event and sends a notification.

#### Backend API flow
- Register a user with `user-service`.
- Authenticate and obtain a JWT token.
- Create an order using `order-service` with product IDs and quantity.
- Confirm `product-service` stock validation if implemented.
- Confirm the notification service consumes the order event.

### 3. Kubernetes deployment tests

#### Deployment health
- Run:

```bash
kubectl -n cloudmart-prod get pods
kubectl -n cloudmart-prod get svc
kubectl -n cloudmart-prod get ingress
```

- Confirm all pods are `Running` and ready.
- Confirm the frontend service has an external `LoadBalancer` hostname.

#### Logs and errors
- Check service logs for errors:

```bash
kubectl -n cloudmart-prod logs deployment/frontend --tail=50
kubectl -n cloudmart-prod logs deployment/product-service --tail=50
kubectl -n cloudmart-prod logs deployment/user-service --tail=50
kubectl -n cloudmart-prod logs deployment/order-service --tail=100
kubectl -n cloudmart-prod logs deployment/notification-service --tail=100
```

- Verify startup logs show successful connection to required backends.
- Confirm notification service logs no longer show SQS permission errors once IAM is fixed.

#### Health endpoints
- If services expose `/ready` and `/health`, confirm they return HTTP 200.
- Use `curl` to verify:

```bash
curl -I http://<service-host>/ready
curl -I http://<service-host>/health
```

### 4. AWS integration tests

#### SQS queue
- Confirm `order-service` publishes messages to the queue.
- Confirm `notification-service` receives and deletes messages from the queue.
- Verify messages are processed without `AccessDenied` errors.

#### SES email delivery
- If `EMAIL_BACKEND=ses`, confirm the sender address is verified.
- Validate that emails are sent or that SES logs show delivery attempts.
- If in sandbox, verify destination email addresses are allowed.

#### DynamoDB / cloud backend
- Confirm `product-service` can read/write product data from the cloud store.
- Verify the service handles both `memory` and `dynamodb` modes if supported.

## Regression tests

- Re-deploy or restart the cluster and confirm services return to healthy state.
- Change a manifest or image tag in Git and verify ArgoCD syncs the new deployment.
- Confirm manual cluster fixes are not required after ArgoCD reconciliation.

## Test checklist

- [ ] Frontend UI loads and shows products
- [ ] User registration and login work
- [ ] Order creation succeeds
- [ ] Order events are published to queue
- [ ] Notification service consumes order events
- [ ] LoadBalancer external hostname responds
- [ ] Kubernetes pods are all `Running`
- [ ] No repeated SQS `AccessDenied` errors in notification logs
- [ ] SES email send flow is enabled and verified
- [ ] ConfigMap values are present in cluster
- [ ] Secrets are not stored in Git
- [ ] ArgoCD sync policy is enabled and healthy

## Notes

- Use `npm` and `python` command-line tools only for local verification.
- Prefer explicit `curl` commands for API validation.
- Document any failure cases and resolution steps in `docs/test-plan.md` or `README.md`.
