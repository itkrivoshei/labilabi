# Tailscale: reach the lab from your own devices (phone) over a private network.
# Off until `make tailscale-login` saves the OAuth client to .homelab/tailscale/.
# The secret never goes into Terraform state: make puts it straight into the cluster.

locals {
  tailscale_on = fileexists("${path.module}/../.homelab/tailscale/client_secret")
}

resource "helm_release" "tailscale_operator" {
  count            = local.tailscale_on ? 1 : 0
  name             = "tailscale-operator"
  namespace        = "tailscale"
  create_namespace = true
  repository       = "https://pkgs.tailscale.com/helmcharts"
  chart            = "tailscale-operator"
  version          = "1.104.7"
  values           = [file("${local.k8s}/tailscale/values.yaml")]
  depends_on       = [helm_release.cilium]
}

data "kubectl_path_documents" "tailscale" {
  pattern = "${local.k8s}/tailscale/manifests/*.yaml"
}

resource "kubectl_manifest" "tailscale" {
  for_each  = { for k, v in data.kubectl_path_documents.tailscale.manifests : k => v if local.tailscale_on }
  yaml_body = each.value
  depends_on = [
    helm_release.tailscale_operator,
    helm_release.headlamp,
    helm_release.kube_prometheus_stack,
    kubectl_manifest.homepage,
    kubectl_manifest.vaultwarden,
    kubectl_manifest.uptime_kuma,
    kubectl_manifest.obsidian,
  ]
}
