#requires -Version 7.0
param(
    [Parameter(Mandatory)]
    [ValidateSet('DeepSeek-V4.1-Flash-1017', 'claude-opus-5-5-fast', 'gpt-6.3-astra')]
    [string]$Model,
    [Parameter(Mandatory)]
    [uri]$GatewayUrl,
    [string]$SubscriptionId = 'fb7dfa70-78b9-4e56-8d2d-fa2eff765241',
    [string]$TenantId = '16b3c013-d300-468d-ac64-7eda0820b6d3'
)

$ErrorActionPreference = 'Stop'
if (!$GatewayUrl.IsAbsoluteUri -or $GatewayUrl.Scheme -ne 'https' -or
    !$GatewayUrl.Host.EndsWith('.ai.gateway.azure.com') -or $GatewayUrl.UserInfo) {
    throw 'Use the existing gateway HTTPS frontend URL without embedded credentials.'
}

$tokenOutput = az account get-access-token --subscription $SubscriptionId `
    --scope https://ai.gateway.azure.com/Data.All --query accessToken --output tsv --only-show-errors 2>&1
if ($LASTEXITCODE -ne 0) {
    $credentialError = ($tokenOutput | Out-String).Trim()
    if ($credentialError -notmatch '\bAADSTS530036\b') {
        throw "Could not obtain an Entra token for AI Gateway inference: $credentialError"
    }
    Write-Warning 'Azure CLI sign-in failed (AADSTS530036); trying the existing Azure Developer CLI sign-in.'
    $tokenJson = azd auth token --tenant-id $TenantId --scope https://ai.gateway.azure.com/Data.All `
        --output json --no-prompt
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not obtain an Entra token using the existing Azure Developer CLI sign-in.'
    }
    $token = ($tokenJson | ConvertFrom-Json).token
} else {
    $token = ($tokenOutput -join "`n").Trim()
}
if ([string]::IsNullOrWhiteSpace($token)) {
    throw 'Could not obtain an Entra token for AI Gateway inference.'
}

$isClaude = $Model -eq 'claude-opus-5-5-fast'
$isAstra = $Model -eq 'gpt-6.3-astra'
$endpoint = if ($isClaude) { 'anthropic/v1/messages' } elseif ($isAstra) { 'openai/v1/responses' } else { 'openai/v1/chat/completions' }
$headers = @{ Authorization = "Bearer $token" }
if ($isClaude) { $headers['anthropic-version'] = '2023-06-01' }
$request = @{ model = $Model }
if ($isAstra) {
    $request.input = 'Reply with exactly MODEL_READY.'
    $request.max_output_tokens = 1024
    $request.store = $false
} else {
    $request.max_tokens = 1024
    $request.messages = @(@{ role = 'user'; content = 'Reply with exactly MODEL_READY.' })
}
$body = $request | ConvertTo-Json -Depth 5
$url = "$($GatewayUrl.AbsoluteUri.TrimEnd('/'))/default/models/$endpoint"
$response = Invoke-WebRequest -Method Post -Uri $url -Headers $headers `
    -ContentType 'application/json' -Body $body -TimeoutSec 180 -SkipHttpErrorCheck
if ($response.StatusCode -ne 200) {
    throw "$Model returned HTTP $($response.StatusCode): $($response.Content)"
}

$payload = $response.Content | ConvertFrom-Json
if ($isClaude) {
    $text = ($payload.content | Where-Object type -eq 'text' | ForEach-Object text) -join ''
    $complete = $payload.stop_reason -eq 'end_turn'
} elseif ($isAstra) {
    $text = ($payload.output | Where-Object type -eq 'message' | ForEach-Object { $_.content } |
        Where-Object type -eq 'output_text' | ForEach-Object text) -join ''
    $complete = $payload.status -eq 'completed' -and $payload.model -match '^gpt-6\.3-astra(?:-|$)'
} else {
    $text = $payload.choices[0].message.content
    $complete = $payload.choices[0].finish_reason -eq 'stop'
}
if (!$complete -or [string]::IsNullOrWhiteSpace($text) -or $text.Trim() -ne 'MODEL_READY') {
    throw "$Model did not return a complete MODEL_READY answer."
}

[pscustomobject]@{
    Model         = $Model
    HttpStatus    = $response.StatusCode
    ResponseModel = $payload.model
    Reply         = $text.Trim()
}
