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

$state = $null
if (Test-Path $statePath) {
    try {
        $state = Get-Content -Path $statePath -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        $state = $null
    }
}

if ($null -eq $state) {
    $state = [PSCustomObject]@{
        conversationId           = $conversationId
        lastUserInput            = if ($payload.lastUserInput) { [string]$payload.lastUserInput } else { "" }
        turnStartedAt            = (Get-Date).ToString("o")
        checklistUpdatedThisTurn = $false
        codeModified             = $false
        filesModified            = @()
        stopRetries              = 0
    }
}

$filePath = ""
if ($payload.toolCall -and $payload.toolCall.args) {
    $argsObj = $payload.toolCall.args
    foreach ($propName in @("Path", "TargetFile", "path", "file_path", "target_file")) {
        if ($argsObj.PSObject.Properties.Name -contains $propName -and $argsObj.$propName) {
            $filePath = [string]$argsObj.$propName
            break
        }
    }
}

if (-not [string]::IsNullOrWhiteSpace($filePath)) {
    $normalized = $filePath -replace "\\", "/"
    if ($normalized -match "(?i)\.agents/workflow/checklist\.md$") {
        $state.checklistUpdatedThisTurn = $true
    } elseif ($normalized -notmatch "(?i)\.agents/workflow/") {
        $filesList = @()
        if ($state.filesModified) {
            $filesList = @($state.filesModified)
        }
        if ($filesList -notcontains $normalized) {
            $filesList += $normalized
        }
        $state.filesModified = $filesList

        if ($normalized -match "(?i)(\.dart|pubspec\.yaml|analysis_options\.yaml)$") {
            $state.codeModified = $true
        }
    }

    $state | ConvertTo-Json -Depth 5 | Set-Content -Path $statePath -Encoding UTF8
}

Write-Output "{}"
exit 0