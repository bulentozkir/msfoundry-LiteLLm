output "gateway_url" {
  description = "Existing gateway HTTPS frontend, read from Azure."
  value       = "https://${data.azapi_resource.gateway.output.properties.frontend.defaultHostname}"
}

output "models" {
  description = "Managed model aliases, deployments, allocations, and native inference URLs. Contains no credentials."
  value = {
    for key, alias in azapi_resource.model_alias : key => {
      alias            = local.models[key].deployment_name
      deployment_id    = azapi_resource.deployment[key].id
      catalog_name     = local.models[key].catalog_name
      version          = local.models[key].version
      sku_name         = local.models[key].sku_name
      capacity         = local.models[key].capacity
      gateway_alias_id = alias.id
      endpoint_urls = [
        for endpoint in local.models[key].endpoints :
        "https://${data.azapi_resource.gateway.output.properties.frontend.defaultHostname}/default/models${endpoint}"
      ]
    }
  }
}
