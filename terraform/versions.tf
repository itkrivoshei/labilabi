terraform {
  required_version = "~> 1.17"

  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "0.13.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "3.3.0"
    }
    kubectl = {
      source  = "alekc/kubectl"
      version = "3.0.3"
    }
    http = {
      source  = "hashicorp/http"
      version = "3.6.3"
    }
  }
}
