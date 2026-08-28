# UserPromptSubmit hook：每次送出訊息時列出可用的 skill / command 清單
#
# 觸發：UserPromptSubmit（使用者每次送出 prompt）
# 行為：永不阻擋（一律 exit 0）。stdout 會被當成 additional context 餵給 Claude
#
# 目的：把「動手前先檢查有沒有適用的 skill」從模型自律變成每回合必然發生的步驟
#
# 說明文件：docs/hooks-guide.md

$ErrorActionPreference = 'Stop'

# 必須明確設成 UTF-8：PowerShell 5.1 的 stdout 預設走系統 ANSI codepage，
# 否則注入給 Claude 的中文全是亂碼（整份清單等於雜訊）。
try {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    $OutputEncoding = [Console]::OutputEncoding
} catch {
    # 非互動環境可能不允許設定，失敗無妨
}

# payload 目前不需要用到任何欄位，但仍要把 stdin 讀完，避免上游寫入時卡住
try {
    [void][Console]::In.ReadToEnd()
} catch {
    exit 0
}

$projectRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$userClaudeDir = Join-Path $env:USERPROFILE '.claude'

# 掃描來源。
# 註：刻意不掃 ~/.claude/plugins/cache/**（superpowers 的 skill）——
# superpowers plugin 自己有 SessionStart hook 已把該清單注入每個 session，
# 重複注入只是每回合多燒 token。日後若要納入，在此陣列多加一筆即可。
$sources = @(
    @{ Path = Join-Path $projectRoot '.claude/skills'; Filter = 'SKILL.md'; Label = '專案' },
    @{ Path = Join-Path $userClaudeDir 'skills';       Filter = 'SKILL.md'; Label = '使用者' },
    @{ Path = Join-Path $userClaudeDir 'commands';     Filter = '*.md';     Label = 'command' }
)

# 讀檔頭的 YAML frontmatter，取出 name / description（現有檔案皆為單行值，不處理多行 scalar）
function Get-FrontmatterEntry {
    param($File, $Label)

    try {
        # 必須指定 -Encoding UTF8：SKILL.md 多為無 BOM 的 UTF-8，
        # PowerShell 5.1 預設會用系統 ANSI 讀，中文描述會變亂碼。
        $head = Get-Content -LiteralPath $File.FullName -TotalCount 20 -Encoding UTF8 -ErrorAction Stop
    } catch {
        return $null
    }

    $name = $null
    $description = $null
    foreach ($line in $head) {
        if (-not $name -and $line -match '^name:\s*(.+?)\s*$') { $name = $Matches[1] }
        if (-not $description -and $line -match '^description:\s*(.+?)\s*$') { $description = $Matches[1] }
    }

    # 抓不到 name 就用檔名/資料夾名 fallback：SKILL.md 用所在資料夾，其餘用檔名
    if (-not $name) {
        if ($File.Name -eq 'SKILL.md') {
            $name = $File.Directory.Name
        } else {
            $name = $File.BaseName
        }
    }
    if (-not $description) { $description = '（無描述）' }

    return "- $name（$Label）：$description"
}

$entries = @()
foreach ($source in $sources) {
    if (-not (Test-Path $source.Path)) { continue }
    try {
        $files = Get-ChildItem -LiteralPath $source.Path -Filter $source.Filter -Recurse -Depth 2 -File -ErrorAction Stop
    } catch {
        continue
    }
    foreach ($file in $files) {
        $entry = Get-FrontmatterEntry -File $file -Label $source.Label
        if ($entry) { $entries += $entry }
    }
}

# 掃不到任何東西就什麼都不輸出，避免注入一份空清單
if ($entries.Count -eq 0) { exit 0 }

Write-Output '本機可用的 skill / slash command（由 UserPromptSubmit hook 自動注入）：'
Write-Output ($entries -join "`n")
Write-Output ''
Write-Output '動手之前先評估上列項目是否與本次任務相關；有相關就先用 Skill tool 呼叫它再開始，全都不相關則直接進行、無需說明。'

exit 0
