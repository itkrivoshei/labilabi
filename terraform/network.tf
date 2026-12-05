# Gateway API CRDs -> Cilium (CNI + kube-proxy replacement + gateway).
# CRDs must exist before Cilium starts, or its gateway controller stays off.

locals {
  gateway_api_version = "v1.6.3" # what Cilium 1.20.5 is built against
  cilium_version      = "1.20.5"
}

data "http" "gateway_api_crds" {
  url = "https://github.com/kubernetes-sigs/gateway-api/releases/download/${local.gateway_api_version}/standard-install.yaml"
}

data "kubectl_file_documents" "gateway_api_crds" {
  content = data.http.gateway_api_crds.response_body
}

resource "kubectl_manifest" "gateway_api_crds" {
  for_each          = data.kubectl_file_documents.gateway_api_crds.manifests
  yaml_body         = each.value
  server_side_apply = true
  wait              = true
}

resource "helm_release" "cilium" {
  name       = "cilium"
  namespace  = "kube-system"
  repository = "https://helm.cilium.io"
  chart      = "cilium"
  version    = local.cilium_version
  timeout    = 600

  values = [yamlencode({
    kubeProxyReplacement = true
    k8sServiceHost       = "${local.cluster_name}-control-plane"
    k8sServicePort       = 6443
    ipam                 = { mode = "kubernetes" }
    operator = {
      replicas  = 1
      resources = { requests = { cpu = "50m", memory = "128Mi" }, limits = { memory = "256Mi" } }
    }
    resources = { requests = { cpu = "100m", memory = "256Mi" }, limits = { memory = "768Mi" } }
    envoy = {
      resources = { requests = { cpu = "50m", memory = "64Mi" }, limits = { memory = "256Mi" } }
    }
    gatewayAPI = {
      enabled     = true
      hostNetwork = { enabled = true } # no LoadBalancer in kind: listen on node ports
    }
    hubble = { enabled = false } # later: Hubble UI
  })]

  depends_on = [kubectl_manifest.gateway_api_crds]
}
