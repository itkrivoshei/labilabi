data "kubectl_path_documents" "vaultwarden" {
  pattern = "${local.k8s}/vaultwarden/manifests/*.yaml"
}

resource "kubectl_manifest" "vaultwarden" {
  for_each   = data.kubectl_path_documents.vaultwarden.manifests
  yaml_body  = each.value
  depends_on = [kubectl_manifest.namespaces, kubectl_manifest.platform]
}
