# Monitoring: kube-prometheus-stack (Prometheus, Grafana), Loki (logs), OTel Collector (collects logs).

resource "helm_release" "kube_prometheus_stack" {
  name             = "kube-prometheus-stack"
  namespace        = "monitoring"
  create_namespace = true
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "94.3.0"
  timeout          = 900
  values           = [file("${local.k8s}/kube-prometheus-stack/values.yaml")]

  depends_on = [helm_release.cilium, helm_release.cert_manager]
}

data "kubectl_path_documents" "kube_prometheus_stack" {
  pattern = "${local.k8s}/kube-prometheus-stack/manifests/*.yaml"
}

resource "kubectl_manifest" "kube_prometheus_stack" {
  for_each   = data.kubectl_path_documents.kube_prometheus_stack.manifests
  yaml_body  = each.value
  depends_on = [helm_release.kube_prometheus_stack, kubectl_manifest.platform]
}

resource "helm_release" "loki" {
  name       = "loki"
  namespace  = "monitoring"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki"
  version    = "7.7.0"
  timeout    = 600
  values     = [file("${local.k8s}/loki/values.yaml")]

  depends_on = [helm_release.kube_prometheus_stack]
}

resource "helm_release" "otel_collector" {
  name       = "otel-collector"
  namespace  = "monitoring"
  repository = "https://open-telemetry.github.io/opentelemetry-helm-charts"
  chart      = "opentelemetry-collector"
  version    = "0.184.1"
  values     = [file("${local.k8s}/otel-collector/values.yaml")]

  depends_on = [helm_release.loki]
}
