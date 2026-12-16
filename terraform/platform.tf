# cert-manager + lab CA + the shared Gateway (k8s/platform/*.yaml).

locals {
  cert_manager_version = "v1.21.3"
}

resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  namespace        = "cert-manager"
  create_namespace = true
  repository       = "oci://quay.io/jetstack/charts"
  chart            = "cert-manager"
  version          = local.cert_manager_version
  timeout          = 600

  values = [yamlencode({
    crds = { enabled = true }
    config = {
      apiVersion       = "controller.config.cert-manager.io/v1alpha1"
      kind             = "ControllerConfiguration"
      enableGatewayAPI = true # issue certs for Gateway listeners automatically
    }
    resources  = { requests = { cpu = "10m", memory = "64Mi" }, limits = { memory = "256Mi" } }
    webhook    = { resources = { requests = { cpu = "10m", memory = "32Mi" }, limits = { memory = "128Mi" } } }
    cainjector = { resources = { requests = { cpu = "10m", memory = "64Mi" }, limits = { memory = "256Mi" } } }
  })]

  depends_on = [helm_release.cilium]
}

data "kubectl_path_documents" "platform" {
  pattern = "${path.module}/../k8s/platform/*.yaml"
}

# Namespaces for apps installed from plain manifests (Helm apps create their own)
resource "kubectl_manifest" "namespaces" {
  for_each  = toset(["gateway", "homepage", "vaultwarden", "uptime-kuma", "obsidian"])
  yaml_body = yamlencode({ apiVersion = "v1", kind = "Namespace", metadata = { name = each.key } })

  depends_on = [helm_release.cilium]
}


resource "kubectl_manifest" "platform" {
  for_each  = data.kubectl_path_documents.platform.manifests
  yaml_body = each.value

  depends_on = [helm_release.cert_manager, kubectl_manifest.namespaces]
}
