# kind cluster: 1 control plane + 1 worker.
# No default CNI and no kube-proxy: Cilium does both.
# Host ports 80/443 (localhost only) go to the Cilium gateway on 8080/8443.

locals {
  cluster_name = "homelab"
  node_image   = "kindest/node:v1.37.0@sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5"
}

resource "kind_cluster" "lab" {
  name            = local.cluster_name
  node_image      = local.node_image
  kubeconfig_path = abspath("${path.module}/../.kube/config")
  wait_for_ready  = false # nodes stay NotReady until Cilium is installed

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    networking {
      disable_default_cni = true
      kube_proxy_mode     = "none"
    }

    node {
      role = "control-plane"

      extra_port_mappings {
        listen_address = "127.0.0.1"
        host_port      = 80
        container_port = 8080
      }
      extra_port_mappings {
        listen_address = "127.0.0.1"
        host_port      = 443
        container_port = 8443
      }
    }

    node {
      role = "worker"
    }
  }
}

provider "helm" {
  kubernetes = {
    host                   = kind_cluster.lab.endpoint
    cluster_ca_certificate = kind_cluster.lab.cluster_ca_certificate
    client_certificate     = kind_cluster.lab.client_certificate
    client_key             = kind_cluster.lab.client_key
  }
}

provider "kubectl" {
  host                   = kind_cluster.lab.endpoint
  cluster_ca_certificate = kind_cluster.lab.cluster_ca_certificate
  client_certificate     = kind_cluster.lab.client_certificate
  client_key             = kind_cluster.lab.client_key
  load_config_file       = false
}
