$ErrorActionPreference = 'Stop'
$testRoot = 'Software\SpotlightFixTest-' + [guid]::NewGuid().ToString('N')
$source = Get-Content -Raw (Join-Path $PSScriptRoot 'Spotlight.ps1')
$source = $source.Replace('Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager',"$testRoot\CDM").Replace('Software\SpotlightRendererFix',"$testRoot\Receipt")
if (!$source.Contains("$testRoot\CDM") -or !$source.Contains("$testRoot\Receipt") -or $source.Contains('Software\Microsoft\')) { throw 'Isolation failed' }
$script = [scriptblock]::Create($source)
$hive = [Microsoft.Win32.Registry]::CurrentUser
$key = $hive.CreateSubKey("$testRoot\CDM")
try {
    $key.SetValue('RotatingLockScreenEnabled',1)
    if ((& $script).Version -ne 'Missing') { throw 'Check failed' }
    & $script -Action Fix -WhatIf | Out-Null
    if ((& $script).Version -ne 'Missing') { throw 'WhatIf wrote a value' }
    & $script -Action Fix | Out-Null
    & $script -Action Fix | Out-Null
    $status = & $script
    if ($status.Version -ne 'String 2' -or !$status.UndoReceipt) { throw 'Fix failed' }
    & $script -Action Undo | Out-Null
    if ((& $script).Version -ne 'Missing') { throw 'Undo failed' }
    $child = $key.CreateSubKey('Renderers\SubscribedContent-338387')
    try { $child.SetValue('Version',3) } finally { $child.Dispose() }
    foreach ($action in 'Fix','Undo') {
        $blocked = $false
        try { & $script -Action $action | Out-Null } catch { $blocked = $true }
        if (!$blocked -or (& $script).Version -ne 'DWord 3') { throw "Guard failed for $action" }
    }
    'PASS: Check, WhatIf, Fix, repeat Fix, Undo, existing value protection'
} finally {
    $key.Dispose()
    if ($testRoot -match '^Software\\SpotlightFixTest-[0-9a-f]{32}$') { $hive.DeleteSubKeyTree($testRoot) }
}
