# Azure Container Registry. Push images as <login_server>/<repository>:<tag>.
# AKS nodes and Container Apps get AcrPull. (Retention policies need the
# Premium SKU; container_registry.retention_count is not applied on Standard.)

locals {
  registry_enabled = local.container_registry.enabled
}

resource "azurerm_container_registry" "this" {
  count = local.registry_enabled ? 1 : 0

  name                          = "cr${substr(local.storage_prefix, 0, 16)}${local.suffix}"
  resource_group_name           = local.resource_group_name
  location                      = var.region
  sku                           = "Standard"
  admin_enabled                 = false
  public_network_access_enabled = true # Standard SKU has no private endpoints
  tags                          = local.tags
}

resource "azurerm_role_assignment" "acr_pull_aks" {
  count = local.registry_enabled && local.k8s_enabled ? 1 : 0

  scope                = azurerm_container_registry.this[0].id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.this[0].kubelet_identity[0].object_id
}

resource "azurerm_role_assignment" "acr_pull_containers" {
  for_each = local.registry_enabled ? local.containers : {}

  scope                = azurerm_container_registry.this[0].id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_container_app.this[each.key].identity[0].principal_id
}
