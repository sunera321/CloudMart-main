# Secrets Management Implementation Plan
## Wiring AWS Secrets Manager → Kubernetes via External Secrets Operator

> **Status:** ✅ Implemented  
> **Affects:** `k8s/base/secret.yaml`, `terraform/`, all service deployments  
> **Chosen approach:** [External Secrets Operator (ESO)](https://external-secrets.io) over Secrets Store CSI Driver

---

## Why We Need This

Right now, `k8s/base/secret.yaml` contains placeholder values that are never populated:

```yaml
# k8s/base/secret.yaml  ← current state
stringData:
  JWT_SECRET: "<REDACTED: use secrets manager>"
  AWS_ACCESS_KEY_ID: "<REDACTED: provision via secrets manager>"
  AWS_SECRET_ACCESS_KEY: "<REDACTED: provision via secrets manager>"
```

Meanwhile, Terraform already provisions real secrets in **AWS Secrets Manager** (e.g., `cloudmart/user-service/prod/db-credentials-*`) and grants IAM permissions to read them — but nothing in Kubernetes actually fetches and uses them. This means:

- The `user-service` pod reads `JWT_SECRET` from a Kubernetes Secret that has a placeholder value → **application may fail or be insecure**
- AWS Secrets Manager secrets are created and charged for, but never consumed
- There is no automated secret rotation path

The goal of this plan is to **close the gap**: automatically sync secrets from AWS Secrets Manager into Kubernetes Secrets, without storing secret values in Git.

---

## Why External Secrets Operator (ESO) Over Secrets Store CSI Driver

| | External Secrets Operator | Secrets Store CSI Driver |
|---|---|---|
| **Secret delivery** | Creates native `kind: Secret` objects | Mounts secrets as files/volumes only |
| **Rotation support** | ✅ Automatic polling & re-sync | ⚠️ Requires pod restart |
| **Works with `secretKeyRef`** | ✅ Yes — existing pod YAML unchanged | ❌ Need to restructure env vars to volume mounts |
| **Complexity** | Lower — familiar CRDs | Higher — requires volume mount changes |
| **Git-friendliness** | ✅ CRDs are safe to commit (no values) | ✅ Also safe |

ESO is the right choice here because:
1. The existing pod manifests already use `secretKeyRef` — ESO produces real `kind: Secret` objects that plug in without restructuring any deployment YAML.
2. ESO supports automated polling so secrets rotate without pod restarts.

---

## Overview of What Will Change

```
AWS Secrets Manager
  ├── cloudmart/user-service/{env}/db-credentials-*   ← already exists (Terraform)
  └── cloudmart/jwt-secret                            ← Step 1: add this

Terraform (new)
  └── secrets.tf                                      ← Step 2: add ESO IAM role

Kubernetes (new)
  ├── k8s/base/cluster-secret-store.yaml              ← Step 3
  ├── k8s/base/external-secret-jwt.yaml               ← Step 4
  ├── k8s/base/external-secret-db.yaml                ← Step 4
  └── k8s/base/kustomization.yaml                     ← Step 5: register new files

k8s/base/secret.yaml                                  ← Step 6: delete (replaced by ESO)
```

---

## Step 1 — Add the `JWT_SECRET` to AWS Secrets Manager

### Why
The `jwt-secret` is currently a placeholder in `secret.yaml` and is not stored anywhere in AWS. We need to create it in Secrets Manager so ESO can pull it.

This must be done **before** ESO is configured — ESO will fail if the upstream secret does not exist yet.

### What to do

Create a new Terraform file `terraform/secrets.tf`:

```hcl
# terraform/secrets.tf

# ---------------------------------------------------------------
# JWT Secret — shared across all services that verify tokens
# ---------------------------------------------------------------
resource "aws_secretsmanager_secret" "jwt_secret" {
  name                    = "cloudmart/jwt-secret"
  description             = "JWT signing secret for CloudMart API authentication"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "jwt_secret_version" {
  secret_id = aws_secretsmanager_secret.jwt_secret.id
  secret_string = jsonencode({
    JWT_SECRET = var.jwt_secret_value
  })
}

output "jwt_secret_arn" {
  value     = aws_secretsmanager_secret.jwt_secret.arn
  sensitive = false
}
```

Add the variable to `terraform/variables.tf`:

```hcl
variable "jwt_secret_value" {
  description = "The JWT signing secret. Must be a strong random string (32+ chars)."
  type        = string
  sensitive   = true
}
```

> **Security note:** Never hard-code `jwt_secret_value`. Pass it at plan/apply time:
> ```bash
> terraform apply -var="jwt_secret_value=$(openssl rand -hex 32)"
> ```
> Or store it in your CI/CD secrets (GitHub Actions secret, AWS SSM, etc.).

---

## Step 2 — Create an IAM Role for the External Secrets Operator

### Why
ESO runs inside the cluster as a pod. It needs AWS credentials to call `secretsmanager:GetSecretValue`. We use **IRSA (IAM Roles for Service Accounts)** — the same pattern already used by `user-service-sa`, `product-service-sa`, etc. in `terraform/iam.tf`.

IRSA is the secure, AWS-recommended approach: no access keys are embedded anywhere; the pod receives short-lived tokens via the EKS OIDC provider.

### What to add to `terraform/secrets.tf`

```hcl
# ---------------------------------------------------------------
# ESO IAM Role (IRSA) — allows the ESO controller pod to read
# secrets from AWS Secrets Manager on behalf of the cluster
# ---------------------------------------------------------------
resource "aws_iam_role" "eso_role" {
  name = "cloudmart-eso-role"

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
            # ESO is installed in the 'external-secrets' namespace by default
            "${local.oidc_provider}:sub" = "system:serviceaccount:external-secrets:external-secrets"
            "${local.oidc_provider}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "eso_secrets_policy" {
  name = "cloudmart-eso-secrets-policy"
  role = aws_iam_role.eso_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "secretsmanager:GetSecretValue"
        # Scope to only CloudMart secrets — principle of least privilege
        Resource = "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:cloudmart/*"
      },
      {
        # ESO also needs DescribeSecret to check metadata (e.g. rotation status)
        Effect   = "Allow"
        Action   = "secretsmanager:DescribeSecret"
        Resource = "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:cloudmart/*"
      }
    ]
  })
}

output "eso_role_arn" {
  value = aws_iam_role.eso_role.arn
}
```

Apply Terraform after these changes and note the output `eso_role_arn` — you will need it in Step 3:

```bash
terraform apply
terraform output eso_role_arn
# → arn:aws:iam::834340105635:role/cloudmart-eso-role
```

---

## Step 3 — Install the External Secrets Operator via Helm

### Why
ESO is a Kubernetes controller — it must be running in the cluster before any `ExternalSecret` or `ClusterSecretStore` resources can be created. It watches for `ExternalSecret` objects and calls AWS Secrets Manager to sync them into real Kubernetes Secrets.

### Option A: Install via Terraform (recommended — keeps infra as code)

Add to `terraform/secrets.tf`:

```hcl
resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = "0.9.13"   # pin to a specific version for reproducibility
  namespace        = "external-secrets"
  create_namespace = true

  set {
    name  = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn"
    value = aws_iam_role.eso_role.arn
  }

  # Wait until ESO CRDs are ready before Terraform marks this as done
  wait = true
}
```

> **Why pin the version?** Helm chart upgrades can introduce breaking changes. Pinning ensures upgrades are explicit and reviewed.

### Option B: Install manually (useful for first-time testing)

```bash
helm repo add external-secrets https://charts.external-secrets.io
helm repo update
helm install external-secrets external-secrets/external-secrets \
  --namespace external-secrets \
  --create-namespace \
  --version 0.9.13 \
  --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"=<eso_role_arn>
```

### Verify installation

```bash
kubectl get pods -n external-secrets
# NAME                                               READY   STATUS    RESTARTS
# external-secrets-xxxxxxx                           1/1     Running   0
# external-secrets-cert-controller-xxxxxxx           1/1     Running   0
# external-secrets-webhook-xxxxxxx                   1/1     Running   0
```

---

## Step 4 — Create a `ClusterSecretStore`

### Why
A `ClusterSecretStore` is the ESO resource that defines **how to connect to AWS Secrets Manager** — the provider, region, and which IAM role to use. It is cluster-scoped (not namespace-scoped), so all namespaces (`cloudmart-staging`, `cloudmart-prod`) can share a single store.

Without this, `ExternalSecret` objects have no way to know which AWS account or region to fetch from.

### Create `k8s/base/cluster-secret-store.yaml`

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ClusterSecretStore
metadata:
  name: aws-secrets-manager
spec:
  provider:
    aws:
      service: SecretsManager
      region: us-east-1          # must match where your secrets live
      auth:
        jwt:
          serviceAccountRef:
            name: external-secrets           # ESO's own ServiceAccount
            namespace: external-secrets      # ESO's namespace
```

> **Why `ClusterSecretStore` and not `SecretStore`?**  
> `SecretStore` is namespace-scoped — you would need one per environment namespace. `ClusterSecretStore` is defined once and reusable across `cloudmart-staging` and `cloudmart-prod`, avoiding duplication.

---

## Step 5 — Create `ExternalSecret` Resources

### Why
An `ExternalSecret` is the instruction to ESO: "fetch these specific keys from AWS Secrets Manager and materialise them as a Kubernetes `Secret` in this namespace." Each `ExternalSecret` maps to one Kubernetes `Secret`.

This is the **core bridge** that was missing — Terraform provisioned the secret in AWS, but nothing in Kubernetes knew to fetch it.

### 5a — JWT Secret (used by `user-service`)

Create `k8s/base/external-secret-jwt.yaml`:

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: cloudmart-jwt-secret
spec:
  # How often ESO re-syncs from AWS (handles rotation automatically)
  refreshInterval: 1h

  secretStoreRef:
    name: aws-secrets-manager
    kind: ClusterSecretStore

  target:
    # This is the name of the Kubernetes Secret ESO will create/update.
    # Must match what user-service.yaml references: cloudmart-secrets
    name: cloudmart-secrets
    creationPolicy: Owner   # ESO owns the lifecycle of this Secret

  data:
    - secretKey: JWT_SECRET          # key in the resulting K8s Secret
      remoteRef:
        key: cloudmart/jwt-secret    # AWS Secrets Manager secret name
        property: JWT_SECRET         # JSON property inside the secret value
```

> **Why `refreshInterval: 1h`?**  
> ESO will check AWS every hour for updated values. If you rotate `JWT_SECRET` in Secrets Manager, Kubernetes will have the new value within an hour — without any manual intervention or pod restart.

### 5b — Database Credentials (used by `user-service`)

Create `k8s/base/external-secret-db.yaml`:

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: user-db-credentials
spec:
  refreshInterval: 1h

  secretStoreRef:
    name: aws-secrets-manager
    kind: ClusterSecretStore

  target:
    name: user-db-credentials    # new K8s Secret for DB creds
    creationPolicy: Owner

  data:
    - secretKey: DB_HOST
      remoteRef:
        # NOTE: The exact secret name suffix (-adb8ce79) comes from the
        # random_id.suffix in Terraform. Use the value from:
        # terraform output user_db_secret_arns
        key: cloudmart/user-service/prod/db-credentials-adb8ce79
        property: host

    - secretKey: DB_PORT
      remoteRef:
        key: cloudmart/user-service/prod/db-credentials-adb8ce79
        property: port

    - secretKey: DB_NAME
      remoteRef:
        key: cloudmart/user-service/prod/db-credentials-adb8ce79
        property: dbname

    - secretKey: DB_USER
      remoteRef:
        key: cloudmart/user-service/prod/db-credentials-adb8ce79
        property: username

    - secretKey: DB_PASSWORD
      remoteRef:
        key: cloudmart/user-service/prod/db-credentials-adb8ce79
        property: password
```

> **Note:** In `k8s/overlays/staging/`, you will patch the `remoteRef.key` to point to the staging path (see Step 9).

---

## Step 6 — Update `user-service.yaml` to Consume the DB Secret

### Why
The DB credentials are now available as a Kubernetes Secret (`user-db-credentials`) created by ESO. The pod should read them as environment variables rather than passing the ARN and having the application call the AWS SDK at runtime.

This removes the need for the application to have AWS SDK knowledge for secret fetching — the infrastructure layer handles it instead, following the 12-factor app principle.

### Changes to `k8s/base/user-service.yaml`

Replace the `SECRET_ID` env var and add individual DB env vars:

```yaml
# BEFORE (current state):
- name: SECRET_ID
  value: "arn:aws:secretsmanager:us-east-1:834340105635:secret:cloudmart/user-service/db-credentials-..."

# AFTER:
- name: DB_HOST
  valueFrom:
    secretKeyRef:
      name: user-db-credentials
      key: DB_HOST
- name: DB_PORT
  valueFrom:
    secretKeyRef:
      name: user-db-credentials
      key: DB_PORT
- name: DB_NAME
  valueFrom:
    secretKeyRef:
      name: user-db-credentials
      key: DB_NAME
- name: DB_USER
  valueFrom:
    secretKeyRef:
      name: user-db-credentials
      key: DB_USER
- name: DB_PASSWORD
  valueFrom:
    secretKeyRef:
      name: user-db-credentials
      key: DB_PASSWORD
```

> **Note:** If the `user-service` application currently reads `SECRET_ID` and calls AWS Secrets Manager directly, the application code will also need updating to read standard environment variables instead. This is the correct approach — the app should not need to know it's running on AWS.

---

## Step 7 — Remove `k8s/base/secret.yaml` and Eliminate Static AWS Credentials

### Why

#### 7a — Remove `secret.yaml`
The `cloudmart-secrets` Kubernetes Secret is now owned and populated by ESO via `external-secret-jwt.yaml`. The old `secret.yaml` with placeholder values must be deleted — if it remains, it will conflict with or overwrite the ESO-managed secret.

```bash
rm k8s/base/secret.yaml
```

#### 7b — Drop the `aws-credentials` Secret Entirely
The current `secret.yaml` also defines an `aws-credentials` secret with `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` placeholders. These should **not** be replaced with ESO — they should be **dropped entirely**.

All services already use IRSA (the `eks.amazonaws.com/role-arn` annotation on their `ServiceAccount` objects). IRSA automatically provides AWS credentials to pods via the EKS token projection mechanism. No static access keys are needed or should ever be stored in Kubernetes.

**Why IRSA is better than static AWS keys:**
- Credentials are short-lived tokens (1 hour), not long-lived static keys
- No secret to rotate, leak, or scan for in code
- Permissions are scoped per service (each SA has its own IAM role)
- Already implemented in this codebase — it was unused only because the placeholder secret was masking the need

---

## Step 8 — Update `k8s/base/kustomization.yaml`

### Why
Kustomize only deploys resources that are explicitly listed. New files are ignored until registered, and deleted files must be removed from the list.

```yaml
# k8s/base/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
  - configmap.yaml
  - frontend.yaml
  - ingress.yaml
  - network-policy-allow.yaml
  - network-policy-default-deny.yaml
  - notification-service.yaml
  - order-service.yaml
  - product-service.yaml
  # secret.yaml ← REMOVED (now managed by ESO)
  - user-service.yaml
  - cluster-secret-store.yaml      # ← ADD
  - external-secret-jwt.yaml       # ← ADD
  - external-secret-db.yaml        # ← ADD
```

---

## Step 9 — Add Environment-Specific Patches in Overlays

### Why
The base `ExternalSecret` for DB credentials references the `prod` secret path. The `staging` overlay must reference the staging path. Kustomize `patches` handle this without duplicating entire files — only the differing fields are overridden.

### `k8s/overlays/staging/external-secret-db-patch.yaml` (new file)

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: user-db-credentials
spec:
  data:
    - secretKey: DB_HOST
      remoteRef:
        key: cloudmart/user-service/staging/db-credentials-adb8ce79
        property: host
    - secretKey: DB_PORT
      remoteRef:
        key: cloudmart/user-service/staging/db-credentials-adb8ce79
        property: port
    - secretKey: DB_NAME
      remoteRef:
        key: cloudmart/user-service/staging/db-credentials-adb8ce79
        property: dbname
    - secretKey: DB_USER
      remoteRef:
        key: cloudmart/user-service/staging/db-credentials-adb8ce79
        property: username
    - secretKey: DB_PASSWORD
      remoteRef:
        key: cloudmart/user-service/staging/db-credentials-adb8ce79
        property: password
```

Register the patch in `k8s/overlays/staging/kustomization.yaml`:

```yaml
patches:
  - path: external-secret-db-patch.yaml
```

---

## Verification Checklist

After completing all steps, run through these checks:

```bash
# 1. Confirm ESO is running
kubectl get pods -n external-secrets

# 2. Confirm ClusterSecretStore is ready
kubectl get clustersecretstore aws-secrets-manager
# READY column should show: True

# 3. Confirm ExternalSecrets are syncing
kubectl get externalsecrets -n cloudmart-prod
# STATUS column should show: SecretSynced

# 4. Confirm the K8s Secrets were created with real (non-placeholder) values
kubectl get secret cloudmart-secrets -n cloudmart-prod -o jsonpath='{.data.JWT_SECRET}' | base64 -d

# 5. Confirm the user-service pod is running and healthy
kubectl get pods -n cloudmart-prod -l app=user-service
kubectl logs -n cloudmart-prod -l app=user-service --tail=50
```

---

## Summary of All Changes

| File | Action | Reason |
|---|---|---|
| `terraform/secrets.tf` (new) | Create | JWT secret in AWS SM + ESO IAM role + Helm install |
| `terraform/variables.tf` | Modify | Add `jwt_secret_value` variable |
| `k8s/base/cluster-secret-store.yaml` (new) | Create | Tells ESO how to connect to AWS Secrets Manager |
| `k8s/base/external-secret-jwt.yaml` (new) | Create | Syncs `JWT_SECRET` from AWS → K8s Secret |
| `k8s/base/external-secret-db.yaml` (new) | Create | Syncs DB credentials from AWS → K8s Secret |
| `k8s/base/user-service.yaml` | Modify | Replace `SECRET_ID` env var with individual `secretKeyRef` entries |
| `k8s/base/secret.yaml` | **Delete** | Replaced entirely by ESO-managed secrets |
| `k8s/base/kustomization.yaml` | Modify | Remove `secret.yaml`, add 3 new ESO resource files |
| `k8s/overlays/staging/` | Modify | Add DB secret path patch for staging environment |

---

## Security Properties Gained After Implementation

- ✅ **No secret values in Git** — `ExternalSecret` CRDs contain only key names, never values
- ✅ **Automatic rotation** — ESO re-syncs on `refreshInterval` without pod restarts
- ✅ **Least privilege** — ESO's IAM role is scoped to `cloudmart/*` secrets only
- ✅ **Audit trail** — all secret reads appear in AWS CloudTrail under the ESO role ARN
- ✅ **No static AWS credentials in cluster** — IRSA tokens are short-lived and auto-rotated by EKS
- ✅ **Centralised secret management** — single source of truth in AWS Secrets Manager
