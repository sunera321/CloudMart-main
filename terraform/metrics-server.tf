# ---------------------------------------------------------------
# terraform/metrics-server.tf
# Installs Kubernetes Metrics Server to collect CPU/Memory usage
# ---------------------------------------------------------------

resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = "3.12.1" # Stable chart version compatible with EKS
  namespace  = "kube-system"

  depends_on = [
    module.eks.eks_managed_node_groups
  ]
}
