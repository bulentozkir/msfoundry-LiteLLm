# Microsoft Foundry and AI Gateway

The active resources are in resource group `rg-foundry-aigateway` in
subscription `fb7dfa70-78b9-4e56-8d2d-fa2eff765241`. The former
`rg-foundry-aigateway-sweden` deployment has been deleted.

The dedicated `Microsoft.ApiManagement/aigateways` resource
`aigw-us-c2yj6j` still runs in **East US 2** with the same **public HTTPS
frontend**. DeepSeek, Claude, and `model-router` use the
`bulento-3340-centralus` project in the `bulento-3340-centralus-resource` Foundry
account in **Central US**. GPT-6.3 Astra uses the existing private
`fdry-aigw-us-c2yj6j` account in **East US 2**, reached through the gateway's
existing outbound subnet. Its Global Standard deployment allows worldwide
inference processing; East US 2 is the resource location, not a processing
boundary. The original 2M-TPM Astra alias still uses `bulento-3340-resource` in
**East US**. DeepSeek now uses the `DeepSeek-V4.1-Flash-1017` catalog model
and alias, alongside separate regular and fast Claude routes. Kimi's deployment,
registration, and alias were removed and replaced with `model-router`.

The gateway uses its managed identity to connect to Foundry, where local key
authentication is disabled. Gateway-wide runtime keys authorize access to all
registered models, not individual models.

The gateway service reports the `Standard` SKU. Check current pricing before
recreating or changing it. **Central US** is the resource location. US Data Zone
Standard processes inference within the US data zone, not exclusively in that
region. Global Standard does not pin processing to the US.

## Models and endpoints

These aliases are deployed and have passed direct gateway inference:

| Gateway alias | Foundry catalog model | Protocol | Deployment type | Tokens/minute | Requests/minute |
|---|---|---|---|---:|---:|
| `DeepSeek-V4.1-Flash-1017` | `DeepSeek-V4.1-Flash-1017`, version `2026-10-17` | OpenAI chat completions | Global Standard | 250,000 | 250 |
| `claude-opus-5-5` | `claude-opus-5-5`, version `2` | Anthropic Messages | Global Standard | 117,000 | 117 |
| `claude-opus-5-5-fast` | `claude-opus-5-5-fast`, version `2` | Anthropic Messages | Global Standard | 10,000 | 10 |
| `bulento-3340-centralus-resource/gpt-6-2-astra` | `gpt-6.2-astra`, version `2026-11-17` | OpenAI chat completions and Responses | US Data Zone Standard | 333,000 | 333 |
| `gpt-6.3-astra` | `gpt-6.3-astra`, version `2026-12-11` | OpenAI chat completions and Responses | Global Standard | 1,000,000 | 1,000 |
| `model-router` | `model-router`, version `2025-11-18` | OpenAI chat completions and Responses | Global Standard | 2,000,000 | 2,000 |
| `bulento-3340-resource/gpt-6-2-astra` (East US) | `gpt-6.2-astra`, version `2026-11-17` | OpenAI chat completions and Responses | Global Standard | 2,000,000 | 2,000 |

These are deployed allocations, not context-window limits.

Claude's active Central US allocation was raised from 40 to 117 units using
all unallocated Global Standard quota. Another 40 units remain assigned to
the retained East US Claude deployment. DeepSeek 1017 uses 250 of its 1,000
approved Global Standard units; Claude fast starts at the catalog default
of 10 units from its separate 63-unit pool. Model router, GPT-6.3 Astra Global
Standard, and the remaining Central US Data Zone Astra deployment use their
separate full approved quota pools; the original East US Astra
allocation remains unchanged. Larger allocations require a reviewed
capacity change within available quota.

GPT-6.3 Astra was moved from Central US Data Zone Standard (333,000 TPM) to
East US 2 Global Standard (1,000,000 TPM) after text and tool-call canary tests.
The existing alias and URLs are unchanged. Its old Central US deployment and
registration were retired after production verification, freeing the former
US Data Zone quota. Other model allocations and networking remain unchanged.

The obsolete `bulento-3340-westus3-resource/gpt-6-2-astra` compatibility
alias was removed after the migration. Each retained Astra alias
has one backend. The East US deployment is separately selectable, not
automatic failover. West US 3 has no remaining model deployments.

Central India did not list any of these four model families. Central US
supports the deployed versions and ties the lowest published Astra Data Zone
short-context rates checked against the Azure Retail Prices API. Its rates
match West US 3, not a new discount; relocating alone does not increase TPM.

`FW-Kimi-K3`, `Kimi-K3.1-Pro`, `gpt-6-astra`, `gpt-chat-latest`, and
`FW-DeepSeek-V4.1-Flash` are no longer in the live gateway inventory.

Use the gateway hostname returned by Azure or the gateway Terraform output,
not a hostname inferred from the resource name. The current operation URLs
are:

```text
https://aigw-us-c2-jcr733hpvms4w.eastus2-01.ai.gateway.azure.com/default/models/openai/v1/chat/completions
https://aigw-us-c2-jcr733hpvms4w.eastus2-01.ai.gateway.azure.com/default/models/openai/v1/responses
https://aigw-us-c2-jcr733hpvms4w.eastus2-01.ai.gateway.azure.com/default/models/anthropic/v1/messages
```

Send a gateway runtime key as `Authorization: Bearer <key>`. Claude requests
also require `anthropic-version: 2023-06-01`. These are gateway credentials,
not Foundry keys or APIM subscription keys. Store them in an approved secret
store and never commit or print them.

### DeepSeek throughput and context

The live DeepSeek route uses Global Standard capacity 250, with
250,000 tokens and 250 requests per minute. The deployed
`DeepSeek-V4.1-Flash-1017` version `2026-10-17` lists a 1,000,000-token context
window and 128,000 output tokens in its
[Azure catalog entry](https://ai.azure.com/catalog/models/DeepSeek-V4.1-Flash-1017);
these are distinct from the per-minute quota. This is an actual model upgrade,
not a rename of the old `DeepSeek-V4-Flash` deployment. The new model supports
only Global Standard in the target account, so inference is no longer
restricted to the US data zone.
Long histories and tool definitions are resent on each turn and can exhaust
the token rate even when replies are short. On a 429, honor the server's
retry delay, reduce or compact history, or wait before retrying. Sustained
larger workloads require a reviewed allocation increase within available
quota, or a quota increase if that pool is exhausted.

Claude fast uses the same model weights as regular Opus 5.5 with a faster,
higher-priced inference configuration. It has its own deployment and quota;
regular Claude is unchanged. See its
[catalog entry](https://ai.azure.com/catalog/models/claude-opus-5-5-fast).
Native fast-mode responses can report `claude-opus-5-5` as the response model.

### Model router

Send `model: model-router` to the OpenAI Chat Completions or Responses URL
above. Foundry [model router](https://learn.microsoft.com/azure/foundry/openai/how-to/model-router-configure)
selects the underlying model for each request in Balanced mode.

## VS Code

The installed **AI Gateway (Entra ID)** provider includes
`gpt-6.3-astra`, `DeepSeek-V4.1-Flash-1017`, and `claude-opus-5-5-fast`, alongside regular Claude,
`model-router`, and the retained East US Astra route.
The router advertises conservative 128,000-context/16,384-output client
limits because its effective limits depend on the selected pool model.
For direct model selection, the catalog limits are:

| Model | Maximum context tokens | Maximum input tokens | Maximum output tokens |
|---|---:|---:|---:|
| [claude-opus-5-5](https://ai.azure.com/catalog/models/claude-opus-5-5), version `2` | 1,000,000 | 1,000,000 | 128,000 |
| [claude-opus-5-5-fast](https://ai.azure.com/catalog/models/claude-opus-5-5-fast), version `2` | 1,000,000 | 1,000,000 | 128,000 |
| [DeepSeek-V4.1-Flash-1017](https://ai.azure.com/catalog/models/DeepSeek-V4.1-Flash-1017), version `2026-10-17` | 1,000,000 | 1,000,000 | 128,000 |
| [gpt-6.2-astra](https://ai.azure.com/catalog/models/gpt-6.2-astra), version `2026-11-17` | 1,050,000 | 922,000 | 128,000 |
| [gpt-6.3-astra](https://ai.azure.com/catalog/models/gpt-6.3-astra), version `2026-12-11` | 1,050,000 | 922,000 | 128,000 |

GPT-6.2 Astra's separate input limit is documented in the
[OpenAI model reference](https://developers.openai.com/api/docs/models/gpt-6.2-astra).
Select **gpt-6.3-astra** under **AI Gateway (Entra ID)** for the East US 2 Global Standard
deployment. It uses the native Responses API with `store: false` and encrypted
reasoning history for tool-result requests. The existing models remain selectable.
Select **gpt-6.2-astra** under **AI Gateway (Entra ID)**. It uses the native
Responses API because this deployment's Chat Completions API rejects tool
requests with reasoning and also rejects the suggested `none` setting.
Responses requests are stateless (`store: false`); encrypted reasoning items
are retained with tool history to support subsequent tool-result requests.

Input and output share each model's context window; these are not additive
allowances or per-minute quotas. The provider advertises an explicit shared
window instead of the former 65,536-input/8,192-output cap, which could reject
static instructions and tool definitions before inference. SDK output-token
requests are honored up to the model's ceiling. Requests without an output
override reserve 8,192 output tokens rather than the full ceiling, reducing
unnecessary token-rate reservations without lowering advertised model
limits. Large or concurrent requests can still exceed Azure TPM/RPM limits.

The provider preserves VS Code system messages (role `3`) for both Chat
Completions and native Claude Messages requests. An
`Unsupported chat message role: 3` error comes from an older local provider,
before Azure inference. Update the provider and restart VS Code; changing
model quotas or Azure configuration does not address that error.

Fully close your VS Code windows and reopen after a provider update. The shared
Copilot agent host can retain an older window's model metadata, so reloading
only one window might not refresh the limits.
For a separate Custom Endpoint model group, keep the gateway runtime key
in VS Code's secure API-key input and configure the
model-level request header with the secure input reference:

```json
"requestHeaders": {
  "Authorization": "Bearer ${apiKey}"
}
```

Claude models additionally use `"apiType": "messages"`, the Anthropic URL,
and `"anthropic-version": "2023-06-01"` in their request headers. A gateway
authentication error mentioning a missing Entra token or `Data.All` can also
mean an invalid gateway key; it does not by itself indicate that Foundry
local keys should be enabled. Check the client credential and retry a new chat.

## Terraform roots and ownership

The [live-model root](terraform/us-models/README.md) manages Central US
DeepSeek 1017 and Claude fast, plus East US 2 Global Standard GPT-6.3 Astra,
their registrations, and their aliases in independent local state.
It reads the existing accounts, gateway, and providers
without changing networking, identities, roles, keys, or other models.
It stages and verifies replacement routes before retiring the old DeepSeek
alias, registration, and deployment.
GPT-6.3 Astra's three ARM-created resources are owned by the retained local
state. Its declarative import blocks record the East US 2 deployment,
registration, and unchanged gateway alias IDs.

The roots below still describe the prior East US 2 configuration. Their state
is separate from the live-model root. Do not apply them to reconcile the live
Central US models; otherwise they can recreate retired deployments or alter
active aliases.

- [US foundation](terraform/us-foundation/README.md) manages the Foundry
  account, project, deployments, VNet, subnets, private endpoint, and DNS.
  The existing resource group is not owned by this root.
- [US AI Gateway](terraform/us-ai-gateway/README.md) has independent state
  and manages the dedicated gateway, identity assignment, model registrations,
  aliases, and runtime-key resource. It reads nonsecret connection metadata
  from the local foundation state.

Restrict access to all Terraform state files: the historical foundation state can
contain Anthropic Marketplace attestation information, and a remote-state
reader can access its complete snapshot. The live-model root instead uses
an ephemeral input and write-only request body for attestation values.
Neither it nor the gateway root retrieves the runtime key. Review plans,
quota, pricing, RBAC, and network changes before applying any root.

The older [APIM foundation](terraform/apim-only/README.md),
[APIM AI Gateway](terraform/apim-ai-gateway/README.md), and
[AI Gateway](manualsteps-apimv2-foundry.md) and
[Standard v2](manualsteps-apimv2-standard.md) portal runbooks describe the
deleted Sweden-era deployment and are retained for historical reference.
Their Terraform state is not the active deployment; do not apply those roots
to manage the new US resources. The former Entra application remains outside
the deleted resource group.

## Customer/model token-usage dashboards

The independent [token-observability root](terraform/token-observability/README.md)
creates Log Analytics, workspace-based Application Insights, and Azure Managed
Grafana in `rg-law`. It imports the Downloads CSV examples into the standard
`AppRequests` and `AppMetrics` tables and provides customer/model token views.
The examples are not a live feed from the AI Gateway; the guide documents
token mappings, missing-sample coverage, costs, and repeatable setup.

## Retained legacy definitions

The original [terraform root](terraform) still contains chat1, chat2,
LiteLLM, and MLflow definitions for later use. They are not part of the active
isolated state and were not deployed. The standalone
[LiteLLM](standalone-litellm) and [MLflow](standalone-mlflow) packages remain
unchanged.
