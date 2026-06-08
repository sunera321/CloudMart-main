# CloudMart Disaster Recovery Plan

This guide outlines the steps and procedures to implement disaster recovery and backup strategies for the CloudMart platform.

## 1. RTO and RPO Targets

In an e-commerce environment like CloudMart, system downtime and data loss directly translate to lost revenue and damaged customer trust. 

*   **RPO (Recovery Point Objective): 1 Hour**
    *   **Justification:** The RPO determines how much data we are willing to lose. For an e-commerce platform, losing order and transaction data is highly disruptive. An RPO of 1 hour ensures minimal disruption. By leveraging DynamoDB Point-in-Time Recovery (PITR), we actually achieve an effective RPO of nearly zero (up to the second).
*   **RTO (Recovery Time Objective): 4 Hours**
    *   **Justification:** The RTO determines how fast we need the system back online. 4 hours provides enough time to re-provision the underlying EKS cluster via Terraform and allow ArgoCD to sync the Kubernetes manifests back to a healthy state, minimizing prolonged storefront downtime.

---

## 2. Database Automated Backups & Point-in-Time Recovery (PITR)

Currently, the Product service uses a DynamoDB table provisioned in Terraform (`terraform/data.tf`). AWS DynamoDB offers built-in Point-in-Time Recovery (PITR), which automatically backs up your data continuously and allows you to restore to any given second in the preceding 35 days (easily satisfying the 7-day retention requirement).

### How to Enable PITR
You simply need to update your Terraform configuration in `terraform/data.tf`:

```hcl
resource "aws_dynamodb_table" "products" {
  name           = "cloudmart-products-${random_id.suffix.hex}"
  billing_mode   = "PAY_PER_REQUEST" 
  hash_key       = "id"

  attribute {
    name = "id"
    type = "S"
  }

  # Add this block to enable automated continuous backups
  point_in_time_recovery {
    enabled = true
  }

  tags = {
    Name        = "cloudmart-products"
    Environment = "dev"
  }
}
```
*Run `terraform apply` after making this change to enable backups.*

### Point-in-Time Recovery Procedure
If a disaster or accidental deletion occurs, you can restore the database using the AWS CLI. Note that DynamoDB restores data to a **new table**.

1. **Identify the exact time** you want to restore to (e.g., `2026-06-08T10:00:00Z`).
2. **Run the restore command:**
   ```bash
   aws dynamodb restore-table-to-point-in-time \
     --source-table-name cloudmart-products-adb8ce79 \
     --target-table-name cloudmart-products-adb8ce79-restored \
     --restore-date-time "2026-06-08T10:00:00Z" \
     --region us-east-1
   ```
3. **Update applications:** Once the table is restored, update your microservice configurations (or Terraform state) to point to the new `-restored` table.

---

## 3. Kubernetes Manifest Backup to Git

Because CloudMart uses ArgoCD for GitOps, the `k8s/` folder in this repository is already the source of truth for your deployments. However, it is a best practice to periodically back up the *actual live state* of the cluster, capturing resources that might have been dynamically generated or manually tweaked.

### Option A: Manual/Scripted Export via `kubectl`
You can run a simple script to dump the live cluster state into YAML files, commit them, and push them to your Git repository.

```bash
#!/bin/bash
# backup-k8s.sh

BACKUP_DIR="k8s-cluster-backup/$(date +%Y-%m-%d)"
mkdir -p "$BACKUP_DIR"

echo "Exporting all Kubernetes resources..."
# Export standard resources across all namespaces
kubectl get all --all-namespaces -o yaml > "$BACKUP_DIR/all-resources.yaml"

# Get doesn't capture everything, specifically grab configmaps and secrets
kubectl get configmaps,secrets,ingress --all-namespaces -o yaml > "$BACKUP_DIR/configs-and-secrets.yaml"

echo "Committing backups to Git..."
git add "$BACKUP_DIR"
git commit -m "Automated K8s cluster backup for $(date +%Y-%m-%d)"
git push origin main
```
*You can configure this script to run daily via a cron job or a scheduled GitHub Action.*

### Option B: Using Velero (Advanced)
If you require full volume backups and a more robust solution than text files:
1. Install **Velero** on your EKS cluster using the Helm provider in Terraform.
2. Configure Velero to use an AWS S3 bucket as its backup storage location.
3. Schedule automatic daily backups:
   ```bash
   velero schedule create daily-backup --schedule="@daily" --include-namespaces default,argocd,prometheus
   ```