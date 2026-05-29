# Argo CD Bootstrap

This directory contains the initial Argo CD bootstrap for CloudMart. It creates
one Argo CD `Application` named `cloudmart` that syncs the Kubernetes manifests
from `k8s/` on the `main` branch.

## Private Repository Credentials

If Argo CD cannot read the GitHub repository anonymously, create a repository
secret from the example and replace the placeholder values before applying it.
Do not commit a real token.

```bash
cp argocd/examples/repository-secret.example.yaml /tmp/cloudmart-repository-secret.yaml
vi /tmp/cloudmart-repository-secret.yaml
kubectl apply -f /tmp/cloudmart-repository-secret.yaml
```

The token should have read access to `https://github.com/sunera321/CloudMart-main.git`.

## Apply The Bootstrap Application

```bash
kubectl apply -f argocd/bootstrap/cloudmart-application.yaml
```

## Check Sync Status

```bash
kubectl -n argocd get applications.argoproj.io cloudmart
kubectl -n argocd get applications.argoproj.io cloudmart -o jsonpath='{.status.sync.status}{"\n"}{.status.health.status}{"\n"}'
```
