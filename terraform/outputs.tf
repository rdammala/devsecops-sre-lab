output "cluster_name" {
  value = kind_cluster.lab.name
}

output "kube_context" {
  value = "kind-${kind_cluster.lab.name}"
}
