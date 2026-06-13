# Create namespace for Prometheus
resource "kubernetes_namespace" "prometheus" {
  metadata {
    name = "prometheus"

    labels = {
      "app.kubernetes.io/name" = "prometheus"
    }
  }

  depends_on = [
    module.eks,
    module.eks.eks_managed_node_groups
  ]
}

# Install Prometheus Stack (Prometheus, Grafana, Alertmanager) using the Helm chart
resource "helm_release" "prometheus" {
  name       = "prometheus"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = "58.2.2"
  namespace  = kubernetes_namespace.prometheus.metadata[0].name

  wait    = true
  timeout = 600

  values = [
    yamlencode({
      grafana = {
        service = {
          type                     = "LoadBalancer"
          loadBalancerSourceRanges = ["0.0.0.0/0"]
        }
      }
      prometheus = {
        prometheusSpec = {
          serviceMonitorSelectorNilUsesHelmValues = false
          podMonitorSelectorNilUsesHelmValues     = false
        }
      }
    })
  ]

  depends_on = [kubernetes_namespace.prometheus]
}

output "prometheus_namespace" {
  description = "Kubernetes namespace where Prometheus is installed"
  value       = kubernetes_namespace.prometheus.metadata[0].name
}

output "grafana_service_command" {
  description = "Command to get the Grafana LoadBalancer hostname"
  value       = "kubectl get svc prometheus-grafana -n ${kubernetes_namespace.prometheus.metadata[0].name}"
}

output "grafana_admin_password_command" {
  description = "Command to retrieve the initial Grafana admin password"
  value       = "kubectl -n ${kubernetes_namespace.prometheus.metadata[0].name} get secret prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 -d && echo"
}
