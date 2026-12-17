mock_provider "azapi" {
  mock_resource "azapi_resource" {
    override_during = plan
    defaults = {
      output = { properties = { provisioningState = "Succeeded" } }
    }
  }
}

variables {
  subscription_id            = "00000000-0000-0000-0000-000000000000"
  resource_group_name        = "rg-test"
  foundry_account_name       = "foundry-test"
  astra_foundry_account_name = "foundry-astra-test"
  gateway_name               = "gateway-test"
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
  target = data.azapi_resource.astra_foundry
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.CognitiveServices/accounts/foundry-astra-test"
    output = {
      location = "eastus2"
      properties = {
        disableLocalAuth    = true
        publicNetworkAccess = "Disabled"
      }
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

override_data {
  target = data.azapi_resource.astra_foundry_provider
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test/workspaces/default/modelProviders/foundry-astra-test"
    output = {
      properties = {
        kind = "Foundry"
        foundry = {
          resourceIds = ["/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.CognitiveServices/accounts/foundry-astra-test"]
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
  target          = azapi_resource.deployment["gpt63_astra"]
  override_during = plan
  values = {
    id     = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.CognitiveServices/accounts/foundry-astra-test/deployments/gpt-6.3-astra"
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

override_resource {
  target          = azapi_resource.gateway_model["gpt63_astra"]
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test/workspaces/default/modelProviders/foundry-astra-test/models/gpt-6-3-astra"
  }
}

override_resource {
  target          = azapi_resource.model_alias["gpt63_astra"]
  override_during = plan
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test/workspaces/default/aliases/gpt-6-3-astra"
  }
}

run "publishes_native_routes_to_new_catalog_deployments" {
  command = plan

  assert {
    condition = alltrue([
      for key in ["deepseek", "claude_fast", "gpt63_astra"] :
      azapi_resource.deployment[key].parent_id == (key == "gpt63_astra" ? data.azapi_resource.astra_foundry.id : data.azapi_resource.foundry.id) &&
      azapi_resource.gateway_model[key].parent_id == (key == "gpt63_astra" ? data.azapi_resource.astra_foundry_provider.id : data.azapi_resource.foundry_provider.id) &&
      azapi_resource.gateway_model[key].body.properties.deployment.resourceId == azapi_resource.deployment[key].id &&
      azapi_resource.gateway_model[key].body.properties.deployment.modelName == azapi_resource.deployment[key].name &&
      azapi_resource.gateway_model[key].body.properties.deployment.modelVersion == azapi_resource.deployment[key].body.properties.model.version &&
      azapi_resource.model_alias[key].body.properties.aliasName == azapi_resource.deployment[key].name &&
      azapi_resource.model_alias[key].body.properties.backendModels[0].resourceId == azapi_resource.gateway_model[key].id
    ])
    error_message = "Each alias must route to its own deployed catalog model in the selected existing account and gateway provider."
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

run "publishes_astra_eastus2_global_without_changing_existing_models" {
  command = plan

  assert {
    condition = (
      azapi_resource.deployment["gpt63_astra"].body.properties.model.name == "gpt-6.3-astra" &&
      azapi_resource.deployment["gpt63_astra"].body.properties.model.version == "2026-12-11" &&
      azapi_resource.deployment["gpt63_astra"].parent_id == data.azapi_resource.astra_foundry.id &&
      data.azapi_resource.astra_foundry.output.location == "eastus2" &&
      azapi_resource.deployment["gpt63_astra"].body.sku.name == "GlobalStandard" &&
      azapi_resource.deployment["gpt63_astra"].body.sku.capacity == 1000 &&
      output.models["gpt63_astra"].endpoint_urls == [
        "https://returned-by-arm.ai.gateway.azure.com/default/models/openai/v1/chat/completions",
        "https://returned-by-arm.ai.gateway.azure.com/default/models/openai/v1/responses"
      ] &&
      azapi_resource.deployment["deepseek"].body.sku.capacity == 250 &&
      azapi_resource.deployment["deepseek"].parent_id == data.azapi_resource.foundry.id &&
      azapi_resource.deployment["claude_fast"].body.sku.capacity == 10 &&
      azapi_resource.deployment["claude_fast"].parent_id == data.azapi_resource.foundry.id
    )
    error_message = "Publish Astra's native endpoints from its East US 2 Global Standard deployment at 1000 units while preserving other model locations and allocations."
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

run "rejects_an_astra_provider_bound_to_another_account" {
  command = plan

  override_data {
    target = data.azapi_resource.astra_foundry_provider
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ApiManagement/aigateways/gateway-test/workspaces/default/modelProviders/foundry-astra-test"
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

  expect_failures = [data.azapi_resource.astra_foundry_provider]
}
