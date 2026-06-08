# CloudMart Kubernetes Backup via Velero

This document explains the setup for automated Kubernetes cluster backups using **Velero** (Option B from the Disaster Recovery Plan). 

## What We Added in Terraform (`terraform/velero.tf`)

We have added a new file, `terraform/velero.tf`, to automate the infrastructure and installation required for Velero.

### 1. Amazon S3 Bucket
Velero needs a place to securely store your Kubernetes manifest files and volume backups. 
*   **The Code:** The `aws_s3_bucket.velero_backups` resource creates a brand new, uniquely named S3 bucket (e.g., `cloudmart-velero-backups-abcd1234`).

### 2. Velero Helm Release
We use Terraform's `helm_release` resource to install the official Velero software directly onto your EKS cluster.
*   **Namespace:** It creates a dedicated `velero` namespace for the backup tool.
*   **Provider Configuration:** It tells Velero to use `aws` as the provider and automatically points it to the S3 bucket created in step 1.
*   **AWS Plugin:** It installs the `velero-plugin-for-aws`, which is required for Velero to communicate with the AWS S3 bucket.

---

## What You Need to Do Next

To activate and use this backup solution, follow these simple steps:

### Step 1: Apply the Infrastructure
Run Terraform to create the bucket and install Velero on your cluster:
```bash
cd terraform
terraform apply
```
*(Type `yes` when prompted).*

### Step 2: Provide IAM Permissions
Velero is installed, but the Kubernetes pods need permission to write to the S3 bucket. 
*   **Note:** In a production environment, you should use IAM Roles for Service Accounts (IRSA). 
*   If you are running this locally for testing and have your AWS CLI configured with admin rights, Velero might inherit those rights. However, the best practice is to attach a policy allowing `s3:PutObject`, `s3:GetObject`, `s3:DeleteObject`, and `s3:ListBucket` for that specific bucket.

### Step 3: Install the Velero CLI (Optional but Recommended)
To easily manage backups from your terminal, install the Velero CLI tool:
*   **Mac (Homebrew):** `brew install velero`
*   **Linux/Windows:** Download the release from the [Velero GitHub repository](https://github.com/vmware-tanzu/velero/releases) and add it to your PATH.

### Step 4: Schedule Daily Backups
Once the setup is applied, you can create the automated daily schedule. Run this command (using the Velero CLI):

```bash
velero schedule create daily-cluster-backup \
  --schedule="@daily" \
  --include-namespaces default,argocd,prometheus
```

*This tells Velero to automatically back up all configurations in the `default`, `argocd`, and `prometheus` namespaces every day at midnight.*

### Step 5: Verify Your Backups
To check that your backups are running successfully, use:
```bash
velero backup get
```
This will list all backups and show their status (e.g., `Completed`, `Failed`).