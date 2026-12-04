locals {
  resource_group_id = "/subscriptions/${var.subscription_id}/resourceGroups/${var.resource_group_name}"
  foundry_id        = "${local.resource_group_id}/providers/Microsoft.CognitiveServices/accounts/${var.foundry_account_name}"
  gateway_id        = "${local.resource_group_id}/providers/Microsoft.ApiManagement/aigateways/${var.gateway_name}"
  workspace_id      = "${local.gateway_id}/workspaces/default"
  provider_id       = "${local.workspace_id}/modelProviders/${var.foundry_account_name}"
  management_api    = "2025-09-01-preview"

  models = {
    deepseek = {
      deployment_name = "DeepSeek-V4.1-Flash-1017"
      catalog_name    = "DeepSeek-V4.1-Flash-1017"
      format          = "DeepSeek"
      version         = "2026-10-17"
      sku_name        = "GlobalStandard"
      capacity        = 250
      endpoints       = ["/openai/v1/chat/completions"]
    }
    claude_fast = {
      deployment_name = "claude-opus-5-5-fast"
      catalog_name    = "claude-opus-5-5-fast"
      format          = "Anthropic"
      version         = "2"
      sku_name        = "GlobalStandard"
      capacity        = 10
      endpoints       = ["/anthropic/v1/messages"]
    }
  }
}

data "azapi_resource" "foundry" {
  type                   = "Microsoft.CognitiveServices/accounts@2025-04-01-preview"
  resource_id            = local.foundry_id
  response_export_values = ["location", "properties.disableLocalAuth"]

  lifecycle {
    postcondition {
      condition     = lower(self.output.location) == "centralus" && self.output.properties.disableLocalAuth
      error_message = "Use the existing Central US account with local key authentication disabled."
    }
  }
}

data "azapi_resource" "gateway" {
  type                   = "Microsoft.ApiManagement/aigateways@${local.management_api}"
  resource_id            = local.gateway_id
  response_export_values = ["properties.frontend.defaultHostname", "properties.provisioningState"]

  lifecycle {
    postcondition {
      condition     = self.output.properties.provisioningState == "Succeeded"
      error_message = "The existing gateway must be healthy before changing its models."
    }
  }
}

data "azapi_resource" "foundry_provider" {
  type                   = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders@${local.management_api}"
  resource_id            = local.provider_id
  response_export_values = ["properties.kind", "properties.foundry.resourceIds"]

  lifecycle {
    postcondition {
      condition = (
        self.output.properties.kind == "Foundry" &&
        contains([for id in self.output.properties.foundry.resourceIds : lower(id)], lower(local.foundry_id))
      )
      error_message = "The existing gateway provider must authenticate to the selected Foundry account."
    }
  }
}

resource "azapi_resource" "deployment" {
  for_each = local.models

  type      = "Microsoft.CognitiveServices/accounts/deployments@2025-10-01-preview"
  name      = each.value.deployment_name
  parent_id = data.azapi_resource.foundry.id
  locks     = [local.foundry_id]

  body = {
    sku = {
      name     = each.value.sku_name
      capacity = each.value.capacity
    }
    properties = {
      model = {
        format  = each.value.format
        name    = each.value.catalog_name
        version = each.value.version
      }
      raiPolicyName        = "Microsoft.DefaultV2"
      versionUpgradeOption = "NoAutoUpgrade"
    }
  }

  sensitive_body = each.value.format == "Anthropic" ? {
    properties = { modelProviderData = var.claude_provider_data }
  } : null
  sensitive_body_version = each.value.format == "Anthropic" ? {
    "properties.modelProviderData" = "1"
  } : null

  schema_validation_enabled = false
  response_export_values    = ["properties.provisioningState"]

  lifecycle {
    postcondition {
      condition     = self.output.properties.provisioningState == "Succeeded"
      error_message = "The model deployment must succeed before its gateway registration is published."
    }
  }
}

resource "azapi_resource" "gateway_model" {
  for_each = local.models

  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders/models@${local.management_api}"
  name      = replace(lower(each.value.deployment_name), "/[^a-z0-9-]+/", "-")
  parent_id = data.azapi_resource.foundry_provider.id

  body = {
    properties = merge({
      displayName        = each.value.deployment_name
      supportedEndpoints = each.value.endpoints
      deployment = {
        resourceId   = azapi_resource.deployment[each.key].id
        modelName    = each.value.deployment_name
        modelVersion = each.value.version
      }
    }, each.value.format == "Anthropic" ? { apiFormat = "AnthropicMessages" } : {})
  }

  schema_validation_enabled = false
}

resource "azapi_resource" "model_alias" {
  for_each = local.models

  type      = "Microsoft.ApiManagement/aigateways/workspaces/aliases@${local.management_api}"
  name      = azapi_resource.gateway_model[each.key].name
  parent_id = "${data.azapi_resource.gateway.id}/workspaces/default"

  body = {
    properties = {
      aliasName = each.value.deployment_name
      backendModels = [{
        resourceId = azapi_resource.gateway_model[each.key].id
      }]
    }
  }

  schema_validation_enabled = false
}
