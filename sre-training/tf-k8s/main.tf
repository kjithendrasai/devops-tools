# ~/sre-training/tf-k8s/main.tf  (separate state, namespace lab-tf)
terraform {
  required_providers {
    kubernetes = { source = "hashicorp/kubernetes", version = "~> 2.38" }
  }
}

variable "image" { type = string }

provider "kubernetes" {
  config_path    = "~/.kube/config"
  config_context = "kind-sre"
}

resource "kubernetes_namespace_v1" "lab" {
  metadata { name = "lab-tf" }
}

resource "kubernetes_deployment_v1" "app" {
  metadata {
    name      = "sre-lab"
    namespace = kubernetes_namespace_v1.lab.metadata[0].name
  }
  spec {
    replicas = 1
    selector { match_labels = { app = "sre-lab" } }
    template {
      metadata { labels = { app = "sre-lab" } }
      spec {
        container {
          name  = "app"
          image = var.image
          port { container_port = 8080 }
        }
      }
    }
  }
}

resource "kubernetes_service_v1" "app" {
  metadata {
    name      = "sre-lab"
    namespace = kubernetes_namespace_v1.lab.metadata[0].name
  }
  spec {
    selector = { app = "sre-lab" }
    port {
      port        = 8080
      target_port = 8080
    }
  }
}
