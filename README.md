# Windows Spotlight Lock Screen Fix

[简体中文](README.zh-CN.md) · [Diagnosis and evidence](#what-failed) · [PowerShell source](Spotlight.ps1) · [Report a result](https://github.com/abyssex/Windows-Spotlight-LockScreen-Fix/issues)

**Desktop Spotlight works, but Win + L keeps showing the default blue wallpaper?** Check whether Windows lost the renderer version for lock-screen subscription `338387`.

In one Windows 11 case, restoring **one missing string** changed the next native refresh from zero images to three landscape/portrait pairs. The user confirmed the new lock screen. Windows handles downloads, rotation and interactive content.

| On the affected account | Before | After |
|---|---|---|
| Renderer version | Missing | `REG_SZ 2` |
| Compatible items | 0 of 3 | 3 of 3 |
| Downloaded images | 0 | 6 |
| Subscription `HasContent` | 0 | 1 |
| Win + L | Default blue | Spotlight photo |

## Check first

1. In **Settings → Personalization → Lock screen**, select **Windows spotlight**. Use the affected Windows account.
2. [Download the release](https://github.com/abyssex/Windows-Spotlight-LockScreen-Fix/releases/latest), extract the source ZIP and open PowerShell in the folder containing `Spotlight.ps1`. Review the script before running it.
3. Run the read-only check. Standard user permissions are sufficient for a typical profile.

```powershell
.\Spotlight.ps1
```

Look for `SpotlightEnabled = 1`, `Version = Missing` and persistent missing pictures. A missing value alone does not establish the diagnosis. A blank status field means unavailable. AssetFiles counts all files in the component's Assets directory. Use the actual lock screen as the final check.

**Already seeing `String 2`?** Skip this fix. Check organization policies, network access and package health separately. [Microsoft's Spotlight configuration guide](https://learn.microsoft.com/windows/configuration/windows-spotlight/)

## Preview and apply

```powershell
.\Spotlight.ps1 -Action Fix -WhatIf
.\Spotlight.ps1 -Action Fix
```

The script adds the missing value under **HKEY_CURRENT_USER** and records an undo receipt. Existing versions are preserved. No scheduled task, service, network request or cache reset is involved. If script execution is restricted, use the manual steps below where permitted.

Wait for Windows to run its next scheduled refresh. In this case it took about 42 minutes after the change. Run the check again and press **Win + L**. A settings preview may lag behind the lock screen. A successful first refresh does not establish long-term rotation.

### Undo a script-created change

```powershell
.\Spotlight.ps1 -Action Undo
```

Undo checks both the receipt and the current value. It leaves empty registry keys in place. The receipt lives at `HKCU\Software\SpotlightRendererFix\338387` as `CreatedVersion`. If another tool later writes the same string, Undo cannot distinguish that write.

### Manual repair

In Registry Editor, export the nearest existing parent key first. Navigate to the path below, creating missing subkeys only where needed.

```text
HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\Renderers\SubscribedContent-338387
```

If `Version` is absent, add a **String Value (REG_SZ)** named `Version` with data `2`. For manual rollback, remove only the value you added. Script Undo requires a script-created receipt.

## What failed

The affected profile received HTTP 200 and three items, then rejected all three before downloading image files. The native trace showed `ResolveExperienceFromCreative` returning `0x80070490`, followed by `CreativeValidationFailed` with `0x8007000B`. These codes alone are not diagnostic.

| Evidence | Observation |
|---|---|
| Short-lived batch file | All three items specified `CDM / LockScreenHotSpots`. The batch disappeared in under a second. |
| Fresh request from a working profile on the same PC | Included `rver=2`. The failing profile omitted it. Both sent the same `cfmt` and `sft`. |
| Anonymous request comparison | Changing the renderer version to 2 yielded three `SubscribedContent` items. |
| Local component and registry | The request builder reads the renderer's `Version`. The working profile had the string `2`. The affected profile lacked that key. |
| Native refresh after repair | Three compatible items, six decodable images and three published cache entries. The user confirmed success. |

The source of the missing key remains unknown. The renderer mechanism is an implementation detail observed on Windows 11 Pro build **26300.10251**. This is a community case study with one confirmed machine. Microsoft may change the behavior.

## Testing and contributions

The original repair was applied manually and verified on the affected PC. The published utility was then tested against a disposable registry branch using Windows PowerShell 5.1. Run `.\Test-Spotlight.ps1` to exercise the check, dry run, repeat application, rollback and existing-value guards.

Reports from other Windows builds are welcome. Include the build, before/after status fields and what Win + L displayed. **Keep raw traces, full request URLs, account identifiers, tokens and registry exports private.**
