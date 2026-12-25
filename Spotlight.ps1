#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess, ConfirmImpact='Medium')]
param(
    [ValidateSet('Check','Fix','Undo')]
    [string]$Action = 'Check'
)
$ErrorActionPreference = 'Stop'
$root = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
$renderer = "$root\Renderers\SubscribedContent-338387"
$marker = 'Software\SpotlightRendererFix\338387'
$hive = [Microsoft.Win32.Registry]::CurrentUser

function Read-RegistryValue([string]$Path, [string]$Name) {
    $key = $hive.OpenSubKey($Path)
    if ($null -eq $key) { return }
    try {
        if ($key.GetValueNames() -contains $Name) {
            [pscustomobject]@{
                Kind = $key.GetValueKind($Name).ToString()
                Value = $key.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            }
        }
    } finally { $key.Dispose() }
}

$version = Read-RegistryValue $renderer 'Version'
$enabled = Read-RegistryValue $root 'RotatingLockScreenEnabled'
$receipt = Read-RegistryValue $marker 'CreatedVersion'
$expected = $version.Kind -eq 'String' -and $version.Value -ceq '2'
$target = "HKCU\$renderer\Version"

if ($Action -eq 'Fix') {
    if ($expected) { Write-Output 'Version is already REG_SZ 2. No change.' }
    elseif ($null -ne $version) { throw 'Existing Version differs. Inspect it manually. No change.' }
    elseif ($enabled.Value -ne 1) { throw 'Select Windows Spotlight on the lock screen in Settings first.' }
    elseif ($null -ne $receipt) { throw 'A previous receipt exists. Inspect the registry before continuing.' }
    elseif ($PSCmdlet.ShouldProcess($target, 'Add missing REG_SZ 2 and save undo receipt')) {
        $key = $hive.CreateSubKey($renderer)
        try {
            if ($key.GetValueNames() -contains 'Version') { throw 'Version changed. Run Check again.' }
            $key.SetValue('Version','2',[Microsoft.Win32.RegistryValueKind]::String)
            try {
                $record = $hive.CreateSubKey($marker)
                try { $record.SetValue('CreatedVersion','2',[Microsoft.Win32.RegistryValueKind]::String) }
                finally { $record.Dispose() }
            } catch {
                if ($key.GetValueKind('Version') -eq 'String' -and $key.GetValue('Version') -ceq '2') {
                    $key.DeleteValue('Version')
                }
                throw
            }
        } finally { $key.Dispose() }
        Write-Output 'Version added. Wait for the next native refresh, then test Win+L.'
    }
}
if ($Action -eq 'Undo') {
    if ($receipt.Kind -ne 'String' -or $receipt.Value -cne '2') { throw 'No matching undo receipt. No change.' }
    if ($null -ne $version -and !$expected) { throw 'Version changed since Fix. No change.' }
    if ($PSCmdlet.ShouldProcess($target, 'Remove the recorded value and undo receipt')) {
        if ($expected) {
            $key = $hive.OpenSubKey($renderer,$true)
            try {
                if ($key.GetValueKind('Version') -ne 'String' -or $key.GetValue('Version') -cne '2') {
                    throw 'Version changed. Undo stopped.'
                }
                $key.DeleteValue('Version')
            } finally { $key.Dispose() }
        }
        $record = $hive.OpenSubKey($marker,$true)
        try { $record.DeleteValue('CreatedVersion',$false) } finally { $record.Dispose() }
    }
}
$version = Read-RegistryValue $renderer 'Version'
$state = Read-RegistryValue "$root\Subscriptions\338387" 'HasContent'
$overlay = Read-RegistryValue $root 'RotatingLockScreenOverlayEnabled'
$assets = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.Windows.ContentDeliveryManager_cw5n1h2txyewy\LocalState\Assets'
$count = if (Test-Path -LiteralPath $assets) { @(Get-ChildItem -LiteralPath $assets -File).Count } else { 0 }
[pscustomobject]@{
    SpotlightEnabled = $enabled.Value
    OverlayEnabled = $overlay.Value
    Version = if ($null -eq $version) { 'Missing' } else { "$($version.Kind) $($version.Value)" }
    HasContent = $state.Value
    AssetFiles = $count
    UndoReceipt = $null -ne (Read-RegistryValue $marker 'CreatedVersion')
}
