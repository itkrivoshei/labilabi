data "kubectl_path_documents" "uptime_kuma" {
  pattern = "${local.k8s}/uptime-kuma/manifests/*.yaml"
}

resource "kubectl_manifest" "uptime_kuma" {
  for_each   = data.kubectl_path_documents.uptime_kuma.manifests
  yaml_body  = each.value
  depends_on = [kubectl_manifest.namespaces, kubectl_manifest.platform]
}
