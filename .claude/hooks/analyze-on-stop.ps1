# Stop hook：本回合有改 Dart 檔時，執行 flutter analyze
#
# 自動化 CLAUDE.md 的規定：「改完程式碼必跑 flutter analyze，不可新增 warning/error」
#
# 行為：
#   - 只在 .dart_tool/claude-analyze-pending 旗標存在時執行（由 after-edit.ps1 設定）
#   - 只對 error 等級 exit 2（回饋給 Claude 修）；warning/info 僅提示
#   - 用重試計數器防無限迴圈：連續 $maxRetries 次仍有 error 就放行並印警告
#
# 為何不用 stop_hook_active 當放行條件（舊版的做法）：
#   Claude 因 error 被退回、修完 .dart 之後，after-edit.ps1 會重放旗標，
#   但此時 stop_hook_active 已是 true —— 舊版會直接 exit 0，
#   導致「修完的那一次完全沒被驗證」。改用計數器才能每次都真的重驗，
#   同時一樣有防迴圈效果。
#
# 說明文件：docs/hooks-guide.md

$ErrorActionPreference = 'Stop'

# 最多退回 Claude 幾次。超過就放行，避免使用者永遠結束不了回合。
$maxRetries = 3

# payload 目前不需要用到任何欄位，但仍要把 stdin 讀完，避免上游寫入時卡住
try {
    [void][Console]::In.ReadToEnd()
} catch {
    # 讀取失敗不影響後續判斷
}

$projectRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$flagFile = Join-Path $projectRoot '.dart_tool/claude-analyze-pending'
$retryFile = Join-Path $projectRoot '.dart_tool/claude-analyze-retries'

# 本回合沒動過 Dart 檔 → 不跑，避免純問答也要等 30 秒
if (-not (Test-Path $flagFile)) { exit 0 }

# 先清旗標：不論結果如何都不該重複觸發。
# Claude 若因 error 被退回並再次改檔，after-edit.ps1 會重新放旗標，下一輪就會再驗一次。
Remove-Item $flagFile -Force -ErrorAction SilentlyContinue

Write-Host '[hook] 偵測到 Dart 檔變更，執行 flutter analyze...'

# 注意：Windows PowerShell 5.1 會把原生指令的 stderr 包成 ErrorRecord，
# 在 $ErrorActionPreference='Stop' 下即使指令成功也會拋例外，
# 因此呼叫 flutter 前必須暫時改成 Continue。
#
# 日後若要把 flutter test 也納入把關，在此處多跑一個指令並合併判斷即可。
$prevEAP = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    $output = & flutter analyze --no-pub 2>&1 | Out-String
} catch {
    $ErrorActionPreference = $prevEAP
    Write-Host "[hook] 無法執行 flutter analyze：$_"
    exit 0
}
$ErrorActionPreference = $prevEAP

# 只把 error 當阻擋條件。專案 baseline 是 0 errors，
# 因此任何 error 都必然是本次新增的 —— 不需要維護 baseline 清單。
$errorLines = @($output -split "`r?`n" | Where-Object { $_ -match '^\s*error\s' })

if ($errorLines.Count -eq 0) {
    # 通過 → 重置計數器，讓下一輪的失敗從第 1 次重新算
    Remove-Item $retryFile -Force -ErrorAction SilentlyContinue

    # warning / info 只提示不阻擋 —— 專案目前有 6 個既存 issue，
    # 若一併阻擋會導致每個回合都卡住
    $noisyLines = @($output -split "`r?`n" | Where-Object { $_ -match '^\s*(warning|info)\s' })
    if ($noisyLines.Count -gt 0) {
        Write-Host "[hook] flutter analyze 通過（0 errors），另有 $($noisyLines.Count) 個 warning/info："
        Write-Host ($noisyLines -join "`n")
    } else {
        Write-Host '[hook] flutter analyze 通過，無任何問題'
    }
    exit 0
}

# --- 以下為「有 error」的路徑 ---

# 讀計數器。任何異常都視同 0：寧可多退一次，也不要因檔案問題而漏驗。
$retries = 0
try {
    if (Test-Path $retryFile) {
        $raw = (Get-Content -LiteralPath $retryFile -Raw -ErrorAction Stop).Trim()
        $parsed = 0
        if ([int]::TryParse($raw, [ref]$parsed)) { $retries = $parsed }
    }
} catch {
    $retries = 0
}

if ($retries -ge $maxRetries) {
    # 逃生口：連續修不好就放行，但要讓使用者清楚看到「還是紅的」
    Remove-Item $retryFile -Force -ErrorAction SilentlyContinue
    Write-Host "[hook] flutter analyze 仍有 $($errorLines.Count) 個 error，已達重試上限（$maxRetries 次），本回合放行。請手動處理："
    Write-Host ($errorLines -join "`n")
    exit 0
}

# 計數器 +1。寫入失敗就放行 —— 否則計數器永遠停在 0，會陷入無限退回。
# 內容是純數字，用 ASCII 寫避免 BOM 影響下次的數字解析。
$next = $retries + 1
try {
    Set-Content -LiteralPath $retryFile -Value $next -Encoding ASCII -ErrorAction Stop
} catch {
    Write-Host "[hook] 無法寫入重試計數器（$_），本回合放行以避免無限迴圈。flutter analyze 仍有 $($errorLines.Count) 個 error。"
    exit 0
}

$msg = @(
    "flutter analyze 發現 $($errorLines.Count) 個 error，請修正後再結束（第 $next/$maxRetries 次）：",
    "",
    ($errorLines -join "`n"),
    "",
    "（本專案 CLAUDE.md 規定：不可新增 warning/error）"
) -join "`n"
[Console]::Error.WriteLine($msg)
exit 2
