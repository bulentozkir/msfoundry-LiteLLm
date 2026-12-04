# Live US model updates

This scoped root manages `DeepSeek-V4.1-Flash-1017` and
`claude-opus-5-5-fast`, their gateway registrations, and their callable aliases.
It reads the existing Central US Foundry account and the existing East US 2
gateway and provider. It does not own or change the resource group, gateway,
providers, runtime keys, identities, roles, networking, or other models.

| Model / alias | Version | SKU | Capacity units | Tokens/minute |
|---|---|---|---:|---:|
| `DeepSeek-V4.1-Flash-1017` | `2026-10-17` | Global Standard | 250 | 250,000 |
| `claude-opus-5-5-fast` | `2` | Global Standard | 10 | 10,000 |

DeepSeek 1017 supports only Global Standard in the target account. Replacing
the old Data Zone deployment therefore changes inference processing from
the US data zone to global processing. Claude fast is a separate, higher-priced
fast-mode deployment; it does not change the regular Claude allocation.
Both models advertise a 1,000,000-token context window and 128,000 output
tokens in the [DeepSeek](https://ai.azure.com/catalog/models/DeepSeek-V4.1-Flash-1017)
and [Claude fast](https://ai.azure.com/catalog/models/claude-opus-5-5-fast)
catalog entries. Those limits are not per-minute allocations.

## State and attestation

Keep this root's local state. Do not apply with empty state after deployment:
recover the state or import the six existing child resources first.
The historical [foundation](../us-foundation/README.md) and
[gateway](../us-ai-gateway/README.md) roots have different state and do not
manage these two models. Do not apply them to reconcile the live configuration.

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
memory. It requires PowerShell 7 and an Azure CLI identity with gateway model
invocation permission. These checks consume inference tokens:

```powershell
$gatewayUrl = terraform -chdir=terraform\us-models output -raw gateway_url
.\terraform\us-models\tests\Test-Models.ps1 -GatewayUrl $gatewayUrl -Model DeepSeek-V4.1-Flash-1017
.\terraform\us-models\tests\Test-Models.ps1 -GatewayUrl $gatewayUrl -Model claude-opus-5-5-fast
```

The initial cutover stages both new deployment/registration/alias sets while
retaining the old DeepSeek route. Only after successful inference are the
old alias, registration, and deployment removed, in that dependency order.
The other live aliases remain unchanged. After any later change, check gateway
inference and the installed VS Code provider before retiring a working route.
