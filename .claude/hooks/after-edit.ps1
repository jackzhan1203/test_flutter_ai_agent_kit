# PostToolUse hook：pubspec.yaml 變更後自動 flutter pub get；記錄 Dart 檔變更旗標
#
# 觸發：Edit / Write
# 行為：永不阻擋（一律 exit 0），只做副作用
#
# 說明文件：docs/hooks-guide.md

$ErrorActionPreference = 'Stop'

try {
    $raw = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) { exit 0 }
    $payload = $raw | ConvertFrom-Json
} catch {
    exit 0
}

$filePath = $payload.tool_input.file_path
if ([string]::IsNullOrWhiteSpace($filePath)) { exit 0 }

$projectRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$normalized = $filePath -replace '\\', '/'

# --- 1. 改到 pubspec.yaml → 自動 flutter pub get ---
# 不做會導致後續所有 import 錯誤都是假象，很容易往錯方向除錯
if ($normalized -match '(^|/)pubspec\.yaml$') {
    Write-Host '[hook] 偵測到 pubspec.yaml 變更，執行 flutter pub get...'
    # 注意：Windows PowerShell 5.1 會把原生指令的 stderr 包成 ErrorRecord，
    # 在 $ErrorActionPreference='Stop' 下即使指令成功也會拋例外，故先改成 Continue。
    $prevEAP = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & flutter pub get --directory "$projectRoot" 2>&1 | Out-String
        if ($LASTEXITCODE -eq 0) {
            Write-Host '[hook] flutter pub get 完成'
        } else {
            # 失敗只提醒，不阻擋 —— 讓 Claude 看到訊息自行判斷
            Write-Host "[hook] flutter pub get 失敗（請手動確認）：`n$output"
        }
    } catch {
        Write-Host "[hook] 無法執行 flutter pub get：$_"
    }
    $ErrorActionPreference = $prevEAP
}

# --- 2. 改到 .dart → 放旗標，供 Stop hook 判斷是否需要跑 analyze ---
# 用旗標而非每次都跑，避免純問答的回合也要等 analyze 30 秒
if ($normalized -match '\.dart$') {
    $flagDir = Join-Path $projectRoot '.dart_tool'
    if (Test-Path $flagDir) {
        $flagFile = Join-Path $flagDir 'claude-analyze-pending'
        try {
            New-Item -ItemType File -Path $flagFile -Force | Out-Null
        } catch {
            # 旗標寫入失敗不影響主流程
        }
    }
}

exit 0
