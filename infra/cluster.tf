resource "kupe_cluster" "todo" {
  name = var.cluster_name

  resources = {
    cpu     = "2"
    memory  = "4Gi"
    storage = "20Gi"
  }
}
