# metrics-server, Headlamp, Homepage.
# Helm values and manifests live in k8s/<app>/.

locals {
  k8s = abspath("${path.module}/../k8s")
}

resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  namespace  = "kube-system"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = "3.14.0"
  values     = [file("${local.k8s}/metrics-server/values.yaml")]
  depends_on = [helm_release.cilium]
}

resource "helm_release" "headlamp" {
  name             = "headlamp"
  namespace        = "headlamp"
  create_namespace = true
  repository       = "https://kubernetes-sigs.github.io/headlamp/"
  chart            = "headlamp"
  version          = "0.46.0"
  values           = [file("${local.k8s}/headlamp/values.yaml")]
  depends_on       = [helm_release.cilium]
}

data "kubectl_path_documents" "headlamp" {
  pattern = "${local.k8s}/headlamp/manifests/*.yaml"
}

resource "kubectl_manifest" "headlamp" {
  for_each   = data.kubectl_path_documents.headlamp.manifests
  yaml_body  = each.value
  depends_on = [helm_release.headlamp, kubectl_manifest.platform]
}

data "kubectl_path_documents" "homepage" {
  pattern = "${local.k8s}/homepage/manifests/*.yaml"
}

resource "kubectl_manifest" "homepage" {
  for_each   = data.kubectl_path_documents.homepage.manifests
  yaml_body  = each.value
  depends_on = [kubectl_manifest.namespaces, kubectl_manifest.platform, helm_release.metrics_server]
}
