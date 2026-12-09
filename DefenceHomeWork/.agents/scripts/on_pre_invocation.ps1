$ErrorActionPreference = "SilentlyContinue"
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)

$rawInput = [Console]::In.ReadToEnd()
if ([string]::IsNullOrWhiteSpace($rawInput)) {
    Write-Output "{}"
    exit 0
}

try {
    $payload = $rawInput | ConvertFrom-Json
} catch {
    Write-Output "{}"
    exit 0
}

$agentsDir = Split-Path -Parent $PSScriptRoot
$workflowDir = Join-Path $agentsDir "workflow"
if (-not (Test-Path $workflowDir)) {
    New-Item -ItemType Directory -Path $workflowDir -Force | Out-Null
}

$conversationId = if ($payload.conversationId) { [string]$payload.conversationId } else { "default" }
$safeId = ($conversationId -replace "[^a-zA-Z0-9_-]", "_")
$statePath = Join-Path $workflowDir "state_$safeId.json"
$lastUserInput = if ($payload.lastUserInput) { [string]$payload.lastUserInput } else { "" }

$existingState = $null
if (Test-Path $statePath) {
    try {
        $existingState = Get-Content -Path $statePath -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        $existingState = $null
    }
}

$isNewTurn = $false
if ($null -eq $existingState) {
    $isNewTurn = $true
} elseif ($existingState.lastUserInput -ne $lastUserInput) {
    $isNewTurn = $true
}

if ($isNewTurn) {
    $newState = [ordered]@{
        conversationId           = $conversationId
        lastUserInput            = $lastUserInput
        turnStartedAt            = (Get-Date).ToString("o")
        checklistUpdatedThisTurn = $false
        codeModified             = $false
        filesModified            = @()
        stopRetries              = 0
    }
    $newState | ConvertTo-Json -Depth 5 | Set-Content -Path $statePath -Encoding UTF8
}

Write-Output "{}"
exit 0