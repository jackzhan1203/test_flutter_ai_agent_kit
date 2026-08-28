# UserPromptSubmit hook：每次送出訊息時注入本回合的驗證要求
#
# 觸發：UserPromptSubmit（使用者每次送出 prompt）
# 行為：永不阻擋（一律 exit 0）。stdout 會被當成 additional context 餵給 Claude
#
# 目的：把 CLAUDE.md 第 4 點「先定義成功條件再動手」從模型自律變成每回合必然出現的提醒。
#       這支只負責「前置提醒」；「有沒有真的驗證過」由 analyze-on-stop.ps1 把關。
#
# 刻意只保留 4 行正文：每回合都會注入，過長會排擠使用者自己的 prompt 並持續燒 token。
#
# 說明文件：docs/hooks-guide.md

$ErrorActionPreference = 'Stop'

# 必須明確設成 UTF-8：PowerShell 5.1 的 stdout 預設走系統 ANSI codepage，
# 否則注入給 Claude 的中文全是亂碼（整段等於雜訊）。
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

Write-Output '本回合驗證要求（由 UserPromptSubmit hook 注入）：'
Write-Output '- 要改程式的話，動手前先用一句話說明「改完跑什麼、什麼結果算通過」；純問答／查詢可略過。'
Write-Output '- 收尾據實回報：沒實際跑過就不要說「已完成」「已修好」。'
Write-Output '- 本專案 flutter analyze 必須 0 errors（Stop hook 會強制，最多退回 3 次）。'

exit 0
