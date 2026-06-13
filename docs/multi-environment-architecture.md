# Multi-Environment Deployment Architecture

This document explains the architecture and deployment strategy for running the CloudMart microservices in both **Staging** and **Production** environments simultaneously on AWS.

## 1. Architectural Overview

To optimize cloud costs, both the staging and production environments share the same underlying compute network, specifically a single AWS Elastic Kubernetes Service (EKS) cluster and a shared Virtual Private Cloud (VPC). However, strict logical isolation is maintained at the data, access, and workload levels.

### The Separation Strategy
*   **Kubernetes Isolation**: Workloads are separated using Kubernetes namespaces (`cloudmart-staging` and `cloudmart-prod`).
*   **Data Isolation**: Every environment gets its own dedicated databases (RDS PostgreSQL) and NoSQL tables (DynamoDB). Data never overlaps.
*   **Queue Isolation**: Each environment has its own dedicated SQS queues for asynchronous messaging.
*   **Security Isolation**: IAM Roles for Service Accounts (IRSA) are provisioned per environment. A Pod in staging can only assume the staging IAM role, granting it access only to staging databases and queues.

## 2. Infrastructure as Code (Terraform)

The Terraform code located in the `terraform/` directory provisions the AWS resources. It is split into two categories:

### Shared Resources (Created Once)
These resources form the foundational layer:
*   `network.tf`: The VPC, subnets, NAT gateways, and routing.
*   `compute.tf`: The EKS Cluster and underlying EC2 node groups.
*   `ecr.tf`: The Elastic Container Registry repositories storing our Docker images. (Images are tagged with commit SHAs, so both environments pull from the same repos).
*   `prometheus.tf` / `argocd.tf` / `velero.tf`: Shared cluster tooling.

### Environment-Specific Resources (Created per Environment)
We use a Terraform variable `environments = ["staging", "prod"]` and Terraform's `for_each` loop to dynamically create duplicates of application resources:
*   `rds.tf`: Creates `cloudmart-user-db-staging` and `cloudmart-user-db-prod`, along with two separate AWS Secrets Manager secrets for the database credentials.
*   `dynamodb_sqs.tf`: Creates `cloudmart-products-staging` / `cloudmart-products-prod` tables and `cloudmart-orders-queue-staging` / `cloudmart-orders-queue-prod` queues.
*   `iam.tf`: Creates two sets of IRSA roles. The trust policies are strictly bound to their respective Kubernetes namespaces (e.g., `system:serviceaccount:cloudmart-staging:user-service-sa`).

## 3. Kubernetes Configuration (Kustomize)

To avoid maintaining duplicate YAML files for staging and production, we use **Kustomize**. The configuration is located in the `k8s/` directory.

### `k8s/base/`
Contains the standard, environment-agnostic Kubernetes manifests (Deployments, Services, ConfigMaps). Notice that these files **do not** specify a `namespace`, and they contain generic configuration values.

### `k8s/overlays/staging/` and `k8s/overlays/prod/`
These directories contain Kustomize overlays. When applied, an overlay:
1.  Imports everything from the `base`.
2.  Forces all resources into the environment-specific namespace (e.g., `cloudmart-staging`).
3.  Applies JSON/YAML patches to inject environment-specific AWS Resource Names (ARNs), Queue URLs, and DynamoDB table names into the ConfigMap and Deployment environment variables.
4.  Patches the ServiceAccounts to attach the correct environment-specific AWS IAM Role ARN.

## 4. CI/CD Workflow (ArgoCD & GitHub)

The deployment pipeline is fully GitOps driven using ArgoCD.

*   **ArgoCD Applications**: In `argocd/bootstrap/`, there are two Application definitions.
    *   **Staging App**: Watches the `dev` branch of this repository and applies the manifests located at `k8s/overlays/staging/`.
    *   **Production App**: Watches the `main` branch of this repository and applies the manifests located at `k8s/overlays/prod/`.

### Deployment Lifecycle
1.  A developer merges a PR into the `dev` branch.
2.  GitHub Actions builds a new Docker image, tags it with the commit SHA, and updates the `k8s/base/` deployments with the new image tag.
3.  ArgoCD detects the change on the `dev` branch and automatically syncs the `k8s/overlays/staging/` configuration to the `cloudmart-staging` namespace.
4.  Once tested, the code is promoted to the `main` branch. ArgoCD detects this and syncs `k8s/overlays/prod/` to the `cloudmart-prod` namespace.

## 5. Provisioning Workflow (The "First Run")

Because Terraform generates dynamic, randomized names for AWS resources (to prevent global naming conflicts), there is a specific order of operations for the initial setup:

1.  **Run Terraform**: Execute `terraform apply`. This provisions all shared and environment-specific resources.
2.  **Extract Outputs**: Note the Terraform outputs for the generated SQS URLs, DynamoDB table names, and Secrets Manager ARNs.
3.  **Update Kustomize Overlays**: Open `k8s/overlays/staging/kustomization.yaml` and `k8s/overlays/prod/kustomization.yaml`. Replace the `PLACEHOLDER` strings in the patches with the actual AWS resource names generated by Terraform.
4.  **Commit and Push**: Commit the updated Kustomize files to Git.
5.  **Deploy via ArgoCD**: Apply the ArgoCD bootstrap configurations to initiate the GitOps sync.