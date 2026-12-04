#requires -Version 7.0
param(
    [Parameter(Mandatory)]
    [ValidateSet('DeepSeek-V4.1-Flash-1017', 'claude-opus-5-5-fast')]
    [string]$Model,
    [Parameter(Mandatory)]
    [uri]$GatewayUrl,
    [string]$SubscriptionId = 'fb7dfa70-78b9-4e56-8d2d-fa2eff765241'
)

$ErrorActionPreference = 'Stop'
if (!$GatewayUrl.IsAbsoluteUri -or $GatewayUrl.Scheme -ne 'https' -or
    !$GatewayUrl.Host.EndsWith('.ai.gateway.azure.com') -or $GatewayUrl.UserInfo) {
    throw 'Use the existing gateway HTTPS frontend URL without embedded credentials.'
}

$token = az account get-access-token --subscription $SubscriptionId `
    --scope https://ai.gateway.azure.com/Data.All --query accessToken --output tsv
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($token)) {
    throw 'Could not obtain an Entra token for AI Gateway inference.'
}

$isClaude = $Model -eq 'claude-opus-5-5-fast'
$endpoint = if ($isClaude) { 'anthropic/v1/messages' } else { 'openai/v1/chat/completions' }
$headers = @{ Authorization = "Bearer $token" }
if ($isClaude) { $headers['anthropic-version'] = '2023-06-01' }
$body = @{
    model      = $Model
    max_tokens = 1024
    messages   = @(@{ role = 'user'; content = 'Reply with exactly MODEL_READY.' })
} | ConvertTo-Json -Depth 5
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
