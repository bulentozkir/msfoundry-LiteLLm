# Live US model updates

This scoped root manages `DeepSeek-V4.1-Flash-1017` and
`claude-opus-5-5-fast`, plus `gpt-6.3-astra`, their gateway registrations, and their callable aliases.
It reads the existing Central US Foundry account for DeepSeek and Claude fast,
and the existing private East US 2 `fdry-aigw-us-c2yj6j` account for Astra.
It reuses the existing East US 2 gateway and both account providers.
It does not own or change the resource group, accounts, gateway,
providers, runtime keys, identities, roles, networking, or other models.

| Model / alias | Version | SKU | Capacity units | Tokens/minute |
|---|---|---|---:|---:|
| `DeepSeek-V4.1-Flash-1017` | `2026-10-17` | Global Standard | 250 | 250,000 |
| `claude-opus-5-5-fast` | `2` | Global Standard | 10 | 10,000 |
| `gpt-6.3-astra` | `2026-12-11` | Global Standard | 1000 | 1,000,000 |

DeepSeek 1017 supports only Global Standard in the target account. Replacing
the old Data Zone deployment therefore changes inference processing from
the US data zone to global processing. Claude fast is a separate, higher-priced
fast-mode deployment; it does not change the regular Claude allocation.
Both models advertise a 1,000,000-token context window and 128,000 output
tokens in the [DeepSeek](https://ai.azure.com/catalog/models/DeepSeek-V4.1-Flash-1017)
and [Claude fast](https://ai.azure.com/catalog/models/claude-opus-5-5-fast)
catalog entries. Those limits are not per-minute allocations.
GPT-6.3 Astra uses its full separate 1000-unit Global Standard quota pool with
1,000 requests/minute. Global Standard allows worldwide inference processing,
not US-only processing. Its existing East US 2 account retains disabled public
network access and disabled local key authentication; the gateway reaches it
through its existing outbound subnet using the existing managed identity.
Its [catalog](https://ai.azure.com/catalog/models/gpt-6.3-astra) lists a
1,050,000-token shared context, 922,000 input tokens, and 128,000 output tokens.
The gateway publishes both Chat Completions and Responses; the VS Code provider
uses stateless Responses with encrypted reasoning history. This is an additive
deployment, not a replacement for GPT-6.2 Astra, model router, or any other model.
The previous Central US Astra deployment and registration were retired only
after a temporary East US 2 canary passed text and tool-call round trips,
the existing alias was switched, and production inference passed. The canary
alias was removed. The public alias and operation URLs did not change.

## State and attestation

Keep this root's local state. Do not apply with empty state after deployment:
recover the state or import all nine existing child resources first.
The three Astra children were created through ARM using the existing Developer
CLI credentials and adopted into the retained local state. The import blocks
in [main.tf](main.tf) record the current East US 2 deployment and registration
plus the unchanged alias. Preserve the original six resources' state and the
three Astra resources; do not initialize an empty state.
The historical [foundation](../us-foundation/README.md) and
[gateway](../us-ai-gateway/README.md) roots have different state and do not
manage these three models. Do not apply them to reconcile the live configuration.

Terraform 1.11 or later is required. Anthropic attestation is an ephemeral,
sensitive input passed to AzAPI's write-only `sensitive_body`, not stored in
the plan or state. Reuse the real attestation from the existing regular Claude
deployment through an access-controlled process environment. Never print it
or commit it in a variable file. The attestation must be supplied again when
applying a saved plan.

From the repository root in PowerShell:

```powershell
terraform -chdir=terraform\us-models init
terraform -chdir=terraform\us-models fmt -check -recursive
terraform -chdir=terraform\us-models validate
terraform -chdir=terraform\us-models test

$deploymentUrl = 'https://management.azure.com/subscriptions/fb7dfa70-78b9-4e56-8d2d-fa2eff765241/resourceGroups/rg-foundry-aigateway/providers/Microsoft.CognitiveServices/accounts/bulento-3340-centralus-resource/deployments/claude-opus-5-5?api-version=2025-10-01-preview'
$env:TF_VAR_claude_provider_data = az rest --method get --url $deploymentUrl --query properties.modelProviderData --output json
if ($LASTEXITCODE -ne 0) { throw 'Could not load the existing Claude attestation.' }
try {
    terraform -chdir=terraform\us-models plan -out=reviewed.tfplan
    if ($LASTEXITCODE -ne 0) { throw 'Terraform planning failed.' }
    terraform -chdir=terraform\us-models show reviewed.tfplan
} finally {
    Remove-Item Env:\TF_VAR_claude_provider_data
}
```

Only after reviewing the saved plan, reload the same attestation and apply:

```powershell
$env:TF_VAR_claude_provider_data = az rest --method get --url $deploymentUrl --query properties.modelProviderData --output json
if ($LASTEXITCODE -ne 0) { throw 'Could not load the existing Claude attestation.' }
try {
    terraform -chdir=terraform\us-models apply -parallelism=1 reviewed.tfplan
    if ($LASTEXITCODE -ne 0) { throw 'Terraform apply failed.' }
} finally {
    Remove-Item Env:\TF_VAR_claude_provider_data
}
```

Apply serially because Foundry serializes deployment updates within an account.
The model URLs come from the gateway's actual frontend hostname.
DeepSeek uses OpenAI Chat Completions; Claude fast uses native Anthropic
Messages and requires `anthropic-version: 2023-06-01`.

The [live smoke test](tests/Test-Models.ps1) uses an Entra token held only in
memory. It requires PowerShell 7 and a signed-in identity with gateway model
invocation permission. It tries the existing Developer CLI sign-in only when
Azure CLI reports `AADSTS530036`, with an explicit warning. These checks consume inference tokens:

```powershell
$gatewayUrl = terraform -chdir=terraform\us-models output -raw gateway_url
.\terraform\us-models\tests\Test-Models.ps1 -GatewayUrl $gatewayUrl -Model DeepSeek-V4.1-Flash-1017
.\terraform\us-models\tests\Test-Models.ps1 -GatewayUrl $gatewayUrl -Model claude-opus-5-5-fast
.\terraform\us-models\tests\Test-Models.ps1 -GatewayUrl $gatewayUrl -Model gpt-6.3-astra
```

The initial cutover stages both new deployment/registration/alias sets while
retaining the old DeepSeek route. Only after successful inference are the
old alias, registration, and deployment removed, in that dependency order.
The other live aliases remain unchanged. After any later change, check gateway
inference and the installed VS Code provider before retiring a working route.
