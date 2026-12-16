data "kubectl_path_documents" "obsidian" {
  pattern = "${local.k8s}/obsidian/manifests/*.yaml"
}

resource "kubectl_manifest" "obsidian" {
  for_each         = data.kubectl_path_documents.obsidian.manifests
  yaml_body        = each.value
  wait_for_rollout = false
  depends_on       = [kubectl_manifest.namespaces, kubectl_manifest.platform]
}
