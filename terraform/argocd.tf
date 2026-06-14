# Create namespace for Argo CD
resource "kubernetes_namespace" "argocd" {
  metadata {
    name = "argocd"

    labels = {
      "app.kubernetes.io/name" = "argocd"
    }
  }

  depends_on = [
    module.eks,
    module.eks.eks_managed_node_groups
  ]
}

# Install Argo CD using the Argo Helm chart
resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = "9.5.15"
  namespace  = kubernetes_namespace.argocd.metadata[0].name

  wait    = true
  timeout = 600

  values = [
    yamlencode({
      server = {
        service = {
          type                     = "LoadBalancer"
          loadBalancerSourceRanges = ["0.0.0.0/0"]
        }
      }
    })
  ]

  depends_on = [kubernetes_namespace.argocd]
}

output "argocd_namespace" {
  description = "Kubernetes namespace where Argo CD is installed"
  value       = kubernetes_namespace.argocd.metadata[0].name
}

output "argocd_server_service_command" {
  description = "Command to get the Argo CD server load balancer hostname"
  value       = "kubectl get svc argocd-server -n ${kubernetes_namespace.argocd.metadata[0].name}"
}

output "argocd_initial_admin_password_command" {
  description = "Command to retrieve the initial Argo CD admin password"
  value       = "kubectl -n ${kubernetes_namespace.argocd.metadata[0].name} get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d && echo"
}
