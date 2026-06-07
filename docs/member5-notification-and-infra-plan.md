# Member 5: Notification Service + Deployment / Infra

## Goal
Own order notification delivery, Kubernetes deployment manifests, and CI/CD plus monitoring setup.

## Primary Files
- `services/notification-service/src/index.js`
- `services/notification-service/package.json`
- `services/notification-service/Dockerfile`
- `k8s/namespace.yaml`
- `k8s/*.yaml`

## Beginner Learning Steps
1. Learn how the notification service consumes events.
2. Learn Kubernetes basics: Deployment, Service, ConfigMap, Secret, Ingress.
3. Learn Docker image and container registry concepts.
4. Learn simple monitoring ideas: health check, logs, alerts.
5. Learn how CI/CD automates build and deploy flows.

## Tasks
- Review notification service code and test local event consumption.
- Build or improve cloud email backend adapter.
- Verify the notification service works locally with the in-memory queue.
- Review or create Kubernetes manifests for all services.
- Add ConfigMap and Secret support for environment values.
- Add specific ArgoCD / GitOps notes describing that manifests in `k8s/` are the source of truth and live cluster changes should be committed.
- Add EKS node group and cluster lifecycle tasks, including start/stop, scaling, and nodegroup naming.
- Add ECR image registry tasks and authentication flow for pushing Docker images.
- Include AWS IAM policy tasks for SQS and SES so pods can receive queue messages and send email.
- Add a network policy placeholder if assignment requires security rules.
- Create a deployment checklist for build, push, deploy, test.
- Add monitoring guidance for health checks and log collection.

## Deliverables
- Working notification service with event consumption and email logic.
- Complete Kubernetes manifests for service deployment.
- Deployment instructions for both local and cluster environments.
- CI/CD / deployment checklist and monitoring notes.
- Notes for AWS-specific deployment details such as EKS nodegroup scaling, ECR image push, and IAM permission setup.

## Helpful Notes
- Start with simple Kubernetes deployments before adding complexity.
- Keep secrets out of version control and use Kubernetes Secrets.
- Use health endpoints for liveness and readiness checks.
- Coordinate with the team to ensure all service environment variables are configured.
