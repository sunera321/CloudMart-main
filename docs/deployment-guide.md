# CloudMart Deployment Guide

This guide explains how to deploy CloudMart both locally and to the Kubernetes/EKS cluster used in this project.

## Overview

CloudMart is a microservice application with:
- `frontend` (React + Nginx)
- `product-service` (Python Flask + DynamoDB)
- `user-service` (Python Flask + authentication)
- `order-service` (Node.js + order event publishing)
- `notification-service` (Node.js + queue consumption + email delivery)

Deployment targets:
- Local development (Docker / docker-compose)
- Kubernetes on AWS EKS using manifests under `k8s/`
- GitOps/ArgoCD as cluster deployment automation

## Local deployment

### Prerequisites
- Docker Desktop or Docker Engine installed
- `docker-compose` available
- Node.js and Python for local development if running services directly

### Build and run locally

From repo root:

```bash
cd /home/sunera/Documents/Could Infa/CloudMart-main (1)/CloudMart-main
docker compose up --build
```

If you only want to build specific services:

```bash
docker build -t cloudmart-frontend ./services/frontend
docker build -t cloudmart-product ./services/product-service
docker build -t cloudmart-user ./services/user-service
docker build -t cloudmart-order ./services/order-service
docker build -t cloudmart-notification ./services/notification-service
```

### Running services directly

Frontend:

```bash
cd services/frontend
npm install
npm run build
```

Product service:

```bash
cd services/product-service
pip install -r requirements.txt
python app.py
```

Order and notification services require the Node.js dependencies from each folder.

## Kubernetes/EKS deployment

### Prerequisites
- `kubectl` configured for the EKS cluster
- `aws` CLI configured with AWS access to the account
- Access to the ECR repo `834340105635.dkr.ecr.us-east-1.amazonaws.com`
- `argocd` CLI or cluster access for ArgoCD
- `terraform` available if you need to recreate or inspect infrastructure

### Build, tag, and push images

Use ECR login first:

```bash
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 834340105635.dkr.ecr.us-east-1.amazonaws.com
```

Build and push images:

```bash
docker build -t 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-frontend:latest ./services/frontend
docker push 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-frontend:latest

docker build -t 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-product:latest ./services/product-service
docker push 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-product:latest

docker build -t 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-user:latest ./services/user-service
docker push 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-user:latest

docker build -t 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-order:latest ./services/order-service
docker push 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-order:latest

docker build -t 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-notification:latest ./services/notification-service
docker push 834340105635.dkr.ecr.us-east-1.amazonaws.com/cloudmart-notification:latest
```

### Kubernetes manifests

The manifests are in `k8s/` and include:
- `namespace.yaml`
- `frontend.yaml`
- `product-service.yaml`
- `user-service.yaml`
- `order-service.yaml`
- `notification-service.yaml`
- `configmap.yaml`
- `aws-credentials` secret manifest
- optional `ingress.yaml`

### ArgoCD / GitOps deployment

This project uses ArgoCD with the `cloudmart` application in namespace `argocd`.
The source of truth is the `k8s/` directory in Git. Do not make permanent live edits in cluster without updating Git.

To sync manually:

```bash
kubectl -n argocd get application cloudmart
kubectl -n argocd patch application cloudmart --type=merge -p '{"spec":{"syncPolicy":{"automated":{"prune":true,"selfHeal":true},"syncOptions":["CreateNamespace=true"]}}}'
```

If ArgoCD is paused or disabled, restore sync before relying on the cluster state.

### Starting/stopping cluster resources

The repo includes a helper script at `scripts/cloudmart-control.sh` to pause ArgoCD and scale the EKS nodegroup.

If the nodegroup name is generated, export it first:

```bash
export NODEGROUP_NAME=cloudmart_nodes-20260528202910224200000001
./scripts/cloudmart-control.sh start
./scripts/cloudmart-control.sh stop
./scripts/cloudmart-control.sh status
```

### Environment configuration

The app uses a Kubernetes ConfigMap for service environment values. Important settings include:
- `AWS_REGION`
- `SQS_QUEUE_URL`
- `NOTIFICATION_EMAIL_BACKEND=ses`
- `FROM_EMAIL`
- `ORDER_QUEUE_BACKEND=sqs`
- `PRODUCT_STORE_BACKEND=dynamodb`

Secrets should be stored in Kubernetes Secrets, not in Git.

### AWS-specific notes

- The cluster currently uses the EC2 node role to access AWS services.
- The node role must have permissions for SQS and SES for order and notification services to work.
- SES sender addresses must be verified in the AWS account if the account is in sandbox mode.

## Deployment verification

After deployment, verify the following:

```bash
kubectl -n cloudmart-prod get pods
kubectl -n cloudmart-prod get svc
kubectl -n cloudmart-prod get configmap
kubectl -n cloudmart-prod logs deployment/notification-service --tail=100
kubectl -n cloudmart-prod logs deployment/order-service --tail=100
```

Check that the frontend service type is `LoadBalancer` and has an external hostname.

## Rollback and maintenance

- Use ArgoCD to roll back if a bad manifest is applied.
- Keep the `k8s/` manifests in sync with the images and service configuration.
- If you update a service image tag, update the deployment manifest in Git and let ArgoCD sync.

## Troubleshooting

### LoadBalancer service keeps reverting
If the service is managed by ArgoCD, update the manifest in `k8s/frontend.yaml` rather than patching the cluster.

### ECR push failures
- Ensure `aws ecr get-login-password` is run from the same OS user that runs Docker.
- Confirm the registry URI and region match the AWS account.

### SQS/SES permission errors
- Attach the required IAM policy to the EKS node role or use IRSA.
- Confirm the node role sees `sqs:ReceiveMessage`, `sqs:DeleteMessage`, and `ses:SendEmail`.

## Recommended next files
- `docs/test-plan.md`
- `docs/architecture.md`
- `README.md` update with quick-start notes
