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

# Only enforce on normal turn completion (NO_TOOL_CALL) and when no background tasks/subagents are running
if ($payload.terminationReason -and $payload.terminationReason -ne "NO_TOOL_CALL") {
    Write-Output "{}"
    exit 0
}
if ($payload.PSObject.Properties.Name -contains "fullyIdle" -and $payload.fullyIdle -eq $false) {
    Write-Output "{}"
    exit 0
}

$agentsDir = Split-Path -Parent $PSScriptRoot
$projectRoot = Split-Path -Parent $agentsDir
$workflowDir = Join-Path $agentsDir "workflow"
$checklistPath = Join-Path $workflowDir "checklist.md"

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
        turnStartedAt            = (Get-Date).AddMinutes(-1).ToString("o")
        checklistUpdatedThisTurn = $false
        codeModified             = $false
        filesModified            = @()
        stopRetries              = 0
    }
}

# Safety guard: prevent infinite loops (allow up to 3 verification retries per turn)
$maxRetries = 3
if ($state.stopRetries -ge $maxRetries) {
    Write-Output "{}"
    exit 0
}

function Block-Stop {
    param([string]$Reason)
    $state.stopRetries = [int]$state.stopRetries + 1
    if (-not (Test-Path $workflowDir)) {
        New-Item -ItemType Directory -Path $workflowDir -Force | Out-Null
    }
    $state | ConvertTo-Json -Depth 5 | Set-Content -Path $statePath -Encoding UTF8
    $response = [ordered]@{
        decision = "continue"
        reason   = $Reason
    }
    Write-Output ($response | ConvertTo-Json -Compress)
    exit 0
}

function Resolve-FlutterExecutable {
    param([string]$RootDir)
    $cmd = Get-Command flutter -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) {
        return $cmd.Source
    }
    $localProps = Join-Path $RootDir "android\local.properties"
    if (Test-Path $localProps) {
        $lines = Get-Content -Path $localProps -Encoding UTF8
        foreach ($line in $lines) {
            if ($line -match "^\s*flutter\.sdk\s*=\s*(.+)$") {
                $sdkPath = ($Matches[1].Trim()) -replace "\\\\", "\"
                $candidate = Join-Path $sdkPath "bin\flutter.bat"
                if (Test-Path $candidate) {
                    return $candidate
                }
            }
        }
    }
    $fallbacks = @(
        "C:\flutter\bin\flutter.bat",
        "C:\src\flutter\bin\flutter.bat",
        (Join-Path $env:USERPROFILE "flutter\bin\flutter.bat")
    )
    foreach ($candidate in $fallbacks) {
        if (Test-Path $candidate) {
            return $candidate
        }
    }
    return $null
}

# 1. Check checklist file existence
if (-not (Test-Path $checklistPath)) {
    Block-Stop "검수 체크리스트 파일(.agents/workflow/checklist.md)이 존재하지 않습니다. 이번 요청과 적용된 스킬/규칙 항목을 .agents/workflow/checklist.md에 기록하고 모든 항목을 검증(status: VERIFIED)한 뒤 종료하세요."
}

# 2. Check whether checklist was updated during this turn
$updatedThisTurn = [bool]$state.checklistUpdatedThisTurn
if (-not $updatedThisTurn -and $state.turnStartedAt) {
    try {
        $turnStart = [DateTimeOffset]::Parse([string]$state.turnStartedAt)
        $fileWrite = [DateTimeOffset](Get-Item $checklistPath).LastWriteTime
        if ($fileWrite -ge $turnStart) {
            $updatedThisTurn = $true
        }
    } catch {}
}

if (-not $updatedThisTurn) {
    Block-Stop "이번 요청에 대한 검수 체크리스트(.agents/workflow/checklist.md)가 아직 갱신되지 않았습니다. 메모리에만 의존하지 말고 .agents/workflow/checklist.md에 이번 요청 항목과 스킬 규칙을 기록하고 모두 검수(status: VERIFIED)한 뒤 종료하세요."
}

# 3. Validate checklist contents
$content = Get-Content -Path $checklistPath -Raw -Encoding UTF8

$uncheckedMatches = [regex]::Matches($content, "(?m)^\s*-\s*\[\s\]\s*(.+)$")
if ($uncheckedMatches.Count -gt 0) {
    $items = @()
    foreach ($m in $uncheckedMatches) {
        $items += "- " + $m.Groups[1].Value.Trim()
    }
    $itemList = ($items | Select-Object -First 10) -join "`n"
    Block-Stop "검수 체크리스트(.agents/workflow/checklist.md)에 미완료 항목($($uncheckedMatches.Count)건)이 남아 있습니다. 아래 항목을 완료·검증하고 [x]로 변경한 뒤 종료하세요:`n$itemList"
}

$checkedMatches = [regex]::Matches($content, "(?m)^\s*-\s*\[[xX]\]\s*.+$")
if ($checkedMatches.Count -eq 0) {
    Block-Stop "검수 체크리스트(.agents/workflow/checklist.md)에 완료된 체크 항목(- [x])이 없습니다. 요청 사항과 검수 항목을 구체적으로 기록하고 검증을 완료하세요."
}

if ($content -notmatch "(?mi)^\s*status\s*:\s*VERIFIED\b") {
    Block-Stop "검수 체크리스트(.agents/workflow/checklist.md)의 상태가 'status: VERIFIED'가 아닙니다. 모든 항목을 재검수한 뒤 'status: VERIFIED'로 변경하세요."
}

# 4. Run flutter analyze + flutter test if code was modified or requires_code_check: true
$requiresCodeCheck = [bool]$state.codeModified -or ($content -match "(?mi)^\s*requires_code_check\s*:\s*true\b")

if ($requiresCodeCheck) {
    $flutterBin = Resolve-FlutterExecutable -RootDir $projectRoot
    if (-not $flutterBin) {
        Block-Stop "코드 변경 검증을 위해 flutter 실행 파일이 필요하지만 찾을 수 없습니다. Flutter SDK 경로를 확인하고 flutter analyze 및 flutter test 통과를 확인하세요."
    }

    Push-Location $projectRoot
    try {
        $dartBin = Join-Path (Split-Path -Parent $flutterBin) "dart.bat"
        if (Test-Path $dartBin) {
            $analyzeOutput = & $dartBin analyze 2>&1
        } else {
            $analyzeOutput = & $flutterBin analyze 2>&1
        }
        $analyzeExit = $LASTEXITCODE
        if ($analyzeExit -ne 0) {
            $tail = ($analyzeOutput | Select-Object -Last 25) -join "`n"
            Block-Stop "자동 검수 실패: 'dart analyze'에서 문제가 발견되었습니다(종료 코드 $analyzeExit). 모든 경고/오류를 수정하고 체크리스트를 갱신한 뒤 다시 종료하세요:`n$tail"
        }

        $testOutput = & $flutterBin test 2>&1
        $testExit = $LASTEXITCODE
        if ($testExit -ne 0) {
            $tail = ($testOutput | Select-Object -Last 25) -join "`n"
            Block-Stop "자동 검수 실패: 'flutter test'가 실패했습니다(종료 코드 $testExit). 테스트를 통과하도록 수정하고 체크리스트를 갱신한 뒤 다시 종료하세요:`n$tail"
        }
    } finally {
        Pop-Location
    }
}

# All checks passed
$state.stopRetries = 0
$state | ConvertTo-Json -Depth 5 | Set-Content -Path $statePath -Encoding UTF8
Write-Output "{}"
exit 0