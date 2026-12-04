mock_provider "azapi" {
  mock_resource "azapi_resource" {
    override_during = plan
    defaults = {
      output = { properties = { provisioningState = "Succeeded" } }
    }
  }
}

variables {
  subscription_id      = "00000000-0000-0000-0000-000000000000"
  resource_group_name  = "rg-test"
  foundry_account_name = "foundry-test"
  gateway_name         = "gateway-test"
  claude_provider_data = {
    organizationName = "Test"
    countryCode      = "US"
    industry         = "technology"
  }
}

override_data {
  target = data.azapi_resource.foundry
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.CognitiveServices/accounts/foundry-test"
    output = {
      location   = "centralus"
      properties = { disableLocalAuth = true }
    }
  }
}

override_data {
  target = data.azapi_resource.gateway
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test"
    output = {
      properties = {
        provisioningState = "Succeeded"
        frontend          = { defaultHostname = "returned-by-arm.ai.gateway.azure.com" }
      }
    }
  }
}

override_data {
  target = data.azapi_resource.foundry_provider
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test/workspaces/default/modelProviders/foundry-test"
    output = {
      properties = {
        kind = "Foundry"
        foundry = {
          resourceIds = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.CognitiveServices/accounts/foundry-test"]
        }
      }
    }
  }
}

override_resource {
  target          = azapi_resource.deployment["deepseek"]
  override_during = plan
  values = {
    id     = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.CognitiveServices/accounts/foundry-test/deployments/DeepSeek-V4.1-Flash-1017"
    output = { properties = { provisioningState = "Succeeded" } }
  }
}

override_resource {
  target          = azapi_resource.deployment["claude_fast"]
  override_during = plan
  values = {
    id     = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.CognitiveServices/accounts/foundry-test/deployments/claude-opus-5-5-fast"
    output = { properties = { provisioningState = "Succeeded" } }
  }
}

override_resource {
  target          = azapi_resource.gateway_model["deepseek"]
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test/workspaces/default/modelProviders/foundry-test/models/deepseek-v4-1-flash-1017"
  }
}

override_resource {
  target          = azapi_resource.gateway_model["claude_fast"]
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test/workspaces/default/modelProviders/foundry-test/models/claude-opus-5-5-fast"
  }
}

run "publishes_native_routes_to_new_catalog_deployments" {
  command = plan

  assert {
    condition = alltrue([
      for key in ["deepseek", "claude_fast"] :
      azapi_resource.deployment[key].parent_id == data.azapi_resource.foundry.id &&
      azapi_resource.gateway_model[key].parent_id == data.azapi_resource.foundry_provider.id &&
      azapi_resource.gateway_model[key].body.properties.deployment.resourceId == azapi_resource.deployment[key].id &&
      azapi_resource.gateway_model[key].body.properties.deployment.modelName == azapi_resource.deployment[key].name &&
      azapi_resource.gateway_model[key].body.properties.deployment.modelVersion == azapi_resource.deployment[key].body.properties.model.version &&
      azapi_resource.model_alias[key].body.properties.aliasName == azapi_resource.deployment[key].name &&
      azapi_resource.model_alias[key].body.properties.backendModels[0].resourceId == azapi_resource.gateway_model[key].id
    ])
    error_message = "Each new alias must route to its own deployed catalog model in the existing account and gateway provider."
  }

  assert {
    condition = (
      azapi_resource.deployment["deepseek"].body.properties.model.name == "DeepSeek-V4.1-Flash-1017" &&
      azapi_resource.deployment["deepseek"].body.properties.model.version == "2026-10-17" &&
      azapi_resource.gateway_model["claude_fast"].body.properties.apiFormat == "AnthropicMessages" &&
      !can(azapi_resource.deployment["claude_fast"].body.properties.modelProviderData) &&
      azapi_resource.deployment["claude_fast"].sensitive_body_version["properties.modelProviderData"] == "1" &&
      output.models["deepseek"].endpoint_urls == ["https://returned-by-arm.ai.gateway.azure.com/default/models/openai/v1/chat/completions"] &&
      output.models["claude_fast"].endpoint_urls == ["https://returned-by-arm.ai.gateway.azure.com/default/models/anthropic/v1/messages"]
    )
    error_message = "Upgrade the actual DeepSeek model, keep Claude attestation write-only, and publish each protocol at the discovered gateway hostname."
  }
}

run "rejects_a_provider_bound_to_another_account" {
  command = plan

  override_data {
    target          = data.azapi_resource.foundry_provider
    override_during = plan
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test/workspaces/default/modelProviders/foundry-test"
      output = {
        properties = {
          kind = "Foundry"
          foundry = {
            resourceIds = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.CognitiveServices/accounts/other-account"]
          }
        }
      }
    }
  }

  expect_failures = [data.azapi_resource.foundry_provider]
}
