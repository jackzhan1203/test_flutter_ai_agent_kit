# PreToolUse + PostToolUse hook：把每一次工具呼叫寫進稽核 log
#
# 觸發：PreToolUse（記 call）與 PostToolUse（記 done），matcher 皆為 *
# 行為：永不阻擋（一律 exit 0）。只寫檔，不呼叫任何外部程式（這是觸發最頻繁的 hook）
#
# 只有 call 沒有對應的 done ⇒ 該次呼叫被使用者拒絕或執行失敗
#
# 說明文件：docs/hooks-guide.md

$ErrorActionPreference = 'Stop'

# PowerShell 5.1 的 stdout 預設走系統 ANSI codepage，中文會變亂碼傳給 Claude。
# 本腳本目前不往 stdout 寫中文，但先設好避免日後加訊息時再踩。
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $OutputEncoding = [Console]::OutputEncoding
} catch {
    # 非互動環境可能不允許設定，失敗無妨
}

try {
    $raw = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) { exit 0 }
    $payload = $raw | ConvertFrom-Json
} catch {
    # payload 解析失敗時什麼都不做，不要因為 hook 自己壞掉而擋住正常工作
    exit 0
}

# --- 判斷階段 ---
# 以 hook_event_name 為主；若該欄位缺失，改用「有沒有 tool_response」推斷
# （PreToolUse 時工具還沒跑，不會有 response）
$eventName = $payload.hook_event_name
$hasResponse = $payload.PSObject.Properties.Name -contains 'tool_response'
switch ($eventName) {
    'PreToolUse'  { $phase = 'call' }
    'PostToolUse' { $phase = 'done' }
    default {
        if ($null -eq $eventName) {
            $phase = if ($hasResponse) { 'done' } else { 'call' }
        } else {
            exit 0
        }
    }
}

# 長值一律截斷：log 是稽核紀錄不是備份，且避免把過長內容（或整段密鑰）落地
function Limit-Value {
    param($Value, $Max = 200)
    if ($null -eq $Value) { return $null }
    $text = [string]$Value
    if ($text.Length -le $Max) { return $text }
    return $text.Substring(0, $Max) + '…(truncated)'
}

$toolName = $payload.tool_name
$input_ = $payload.tool_input

# --- 抽出各工具的關鍵參數 ---
# 未知工具只記頂層 key 名稱、不記值：至少留下形狀，又不會誤把敏感值寫進磁碟
$argsSummary = $null
if ($null -ne $input_) {
    switch ($toolName) {
        { $_ -in 'Read', 'Edit', 'Write', 'NotebookEdit' } { $argsSummary = Limit-Value $input_.file_path }
        { $_ -in 'Bash', 'PowerShell' }                    { $argsSummary = Limit-Value $input_.command }
        'Grep'  { $argsSummary = Limit-Value "$($input_.pattern) @ $($input_.path)" }
        'Glob'  { $argsSummary = Limit-Value $input_.pattern }
        'Skill' { $argsSummary = Limit-Value $input_.skill }
        { $_ -in 'Agent', 'Task' } { $argsSummary = Limit-Value $input_.description }
        'WebFetch'  { $argsSummary = Limit-Value $input_.url }
        'WebSearch' { $argsSummary = Limit-Value $input_.query }
        default {
            $keys = $input_.PSObject.Properties.Name
            if ($keys) { $argsSummary = 'keys: ' + ($keys -join ',') }
        }
    }
}

$entry = [ordered]@{
    ts      = (Get-Date -Format 'o')
    session = if ($payload.session_id) { ([string]$payload.session_id).Substring(0, [Math]::Min(8, ([string]$payload.session_id).Length)) } else { $null }
    # tool_use_id 讓 call 與 done 能精確配對（否則只能靠 tool + 時間猜）
    id      = $payload.tool_use_id
    phase   = $phase
    tool    = $toolName
    args    = $argsSummary
}

# done 階段補記結果：tool_response 帶錯誤欄位就算 error
if ($phase -eq 'done') {
    $status = 'ok'
    $resp = $payload.tool_response
    if ($null -ne $resp -and $resp -isnot [string]) {
        $respKeys = $resp.PSObject.Properties.Name
        if (($respKeys -contains 'is_error') -and $resp.is_error) { $status = 'error' }
        elseif (($respKeys -contains 'error') -and $resp.error) { $status = 'error' }
    }
    $entry['status'] = $status
    $entry['ms'] = $payload.duration_ms
}

$projectRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$logDir = Join-Path $projectRoot '.claude/logs'

# append 一行 UTF-8（不寫 BOM，JSONL 每行都要能直接 parse）。
# 平行工具呼叫會有多個 hook process 同時 append，撞到檔案鎖就重試。
# 重試預算約 1 秒（實測曾在只重試 100ms 時靜默掉行——掉一筆 done 會被誤讀成「呼叫被拒絕」）。
function Add-LogLine {
    param($Path, $Line)
    for ($i = 0; $i -lt 25; $i++) {
        try {
            [System.IO.File]::AppendAllText($Path, $Line + "`r`n", [System.Text.UTF8Encoding]::new($false))
            return $true
        } catch {
            Start-Sleep -Milliseconds 40
        }
    }
    return $false
}

try {
    if (-not (Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }

    $today = Get-Date -Format 'yyyy-MM-dd'
    $logPath = Join-Path $logDir ('tool-calls-{0}.jsonl' -f $today)
    $line = $entry | ConvertTo-Json -Compress -Depth 4

    # 共用檔案搶不到就退到 PID 專屬檔（不可能被別的 process 鎖住），
    # 確保「寧可分散在兩個檔，也不要靜默掉一筆紀錄」。查詢時用 *.jsonl 一起讀。
    if (-not (Add-LogLine -Path $logPath -Line $line)) {
        $fallback = Join-Path $logDir ('tool-calls-{0}.pid{1}.jsonl' -f $today, $PID)
        [void](Add-LogLine -Path $fallback -Line $line)
    }
} catch {
    # 稽核紀錄寫不進去，絕不可以連帶擋掉工具呼叫
}

exit 0
