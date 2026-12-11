# Terraform example for the CoretiShield agent.
#
# The enrollment token and credentials are passed in as sensitive variables
# (from your secret store or TF_VAR_* environment variables), never written
# into this file. Terraform keeps them in its state: protect the state.

terraform {
  required_version = ">= 1.5"
  required_providers {
    helm       = { source = "hashicorp/helm", version = ">= 2.12, < 3.0" }
    kubernetes = { source = "hashicorp/kubernetes", version = ">= 2.25" }
  }
}

variable "cluster_name" {
  description = "Cluster name shown in the CoretiShield portal with the enrollment token"
  type        = string
}

variable "enrollment_token" {
  description = "Cluster enrollment token from the CoretiShield portal"
  type        = string
  sensitive   = true
}

variable "access_client_id" {
  description = "Access client ID given by CoretiSec"
  type        = string
  sensitive   = true
}

variable "access_client_secret" {
  description = "Access client secret given by CoretiSec"
  type        = string
  sensitive   = true
}

variable "image_pull_dockerconfigjson" {
  description = "Docker config JSON with the pull credential for the agent image"
  type        = string
  sensitive   = true
}

resource "kubernetes_namespace" "agent" {
  metadata {
    name = "coretishield-agent"
    labels = {
      "pod-security.kubernetes.io/enforce" = "privileged"
    }
  }
}

resource "kubernetes_secret" "enroll" {
  metadata {
    name      = "cshield-agent-enroll"
    namespace = kubernetes_namespace.agent.metadata[0].name
  }
  data = {
    "enrollment-token"     = var.enrollment_token
    "access-client-id"     = var.access_client_id
    "access-client-secret" = var.access_client_secret
  }
}

resource "kubernetes_secret" "pull" {
  metadata {
    name      = "cshield-agent-pull"
    namespace = kubernetes_namespace.agent.metadata[0].name
  }
  type = "kubernetes.io/dockerconfigjson"
  data = {
    ".dockerconfigjson" = var.image_pull_dockerconfigjson
  }
}

resource "helm_release" "agent" {
  name       = "coretishield-agent"
  namespace  = kubernetes_namespace.agent.metadata[0].name
  repository = "https://coretisec.github.io/helm-charts"
  chart      = "coretishield-agent"
  version    = "0.8.1" # pin the chart version; raise it to upgrade the agent

  values = [yamlencode({
    cluster          = { name = var.cluster_name }
    environment      = "production"
    criticality      = "high"
    enrollment       = { existingSecret = kubernetes_secret.enroll.metadata[0].name, clusterToken = true }
    imagePullSecrets = [{ name = kubernetes_secret.pull.metadata[0].name }]
  })]
}
