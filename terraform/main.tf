terraform {
  required_version = ">= 1.5"
  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "~> 0.5"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.30"
    }
  }
}

resource "kind_cluster" "lab" {
  name           = var.cluster_name
  wait_for_ready = true
}

provider "kubernetes" {
  host                   = kind_cluster.lab.endpoint
  client_certificate     = kind_cluster.lab.client_certificate
  client_key             = kind_cluster.lab.client_key
  cluster_ca_certificate = kind_cluster.lab.cluster_ca_certificate
}

resource "kubernetes_namespace" "app" {
  metadata { name = "agreements" }
}

resource "kubernetes_namespace" "monitoring" {
  metadata { name = "monitoring" }
}
