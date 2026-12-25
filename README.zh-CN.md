# Windows 聚焦锁屏蓝图修复指南

[English](README.md) · [查看脚本](Spotlight.ps1) · [下载版本](https://github.com/abyssex/Windows-Spotlight-LockScreen-Fix/releases/latest)

**桌面聚焦正常，按 Win + L 却一直显示默认蓝图？** 先检查当前用户的锁屏订阅是否缺少渲染器版本。渲染器负责把微软返回的内容转换成 Windows 能显示的锁屏画面。

本例只补回一个注册表字符串，Windows 在下一次自动刷新时下载了 6 张图片。用户已确认实际锁屏恢复。轮换和互动功能继续由 Windows 原生聚焦管理。

| 主账户实测 | 修复前 | 修复后 |
|---|---|---|
| 渲染器版本 | 缺失 | 字符串 2 |
| 兼容内容 | 0 条 | 3 条 |
| 图片 | 0 张 | 横屏 3 张，竖屏 3 张 |
| 已发布内容标记 HasContent | 0 | 1 |
| Win + L | 默认蓝图 | 聚焦风景图 |

## 一、先检查

在出问题的账户打开「设置 → 个性化 → 锁屏界面」，选择「Windows 聚焦」。从发布页下载并解压源代码 ZIP，在包含 `Spotlight.ps1` 的文件夹中打开 PowerShell。先查看脚本，再运行只读检查。一般使用普通账户权限即可。

```powershell
.\Spotlight.ps1
```

| 检查项 | 含义 |
|---|---|
| SpotlightEnabled | 1 表示已开启锁屏聚焦 |
| OverlayEnabled | 1 表示已开启锁屏叠加内容 |
| Version | Missing 表示版本值缺失，String 2 表示版本已正确设置 |
| HasContent | 1 表示订阅已有内容 |
| AssetFiles | 组件图片目录中的文件总数，可能包含其他内容 |
| UndoReceipt | True 表示工具有回退记录 |

空白代表未读到相应信息。只有在长期显示蓝图、聚焦已开启且版本缺失时才建议尝试。看到 `String 2` 就跳过本修复。组织管理的电脑还应检查策略。[微软聚焦配置说明](https://learn.microsoft.com/zh-cn/windows/configuration/windows-spotlight/)

## 二、预演并修复

第一行预览将执行的操作，第二行写入缺失值。

```powershell
.\Spotlight.ps1 -Action Fix -WhatIf
.\Spotlight.ps1 -Action Fix
```

脚本只补当前账户缺失的版本值并记录回退信息。遇到已有版本会保留原值。脚本离线运行，不安装常驻程序、不创建定时任务、不清空图片缓存。

等待 Windows 自己刷新。本例从写入到自动下载约 42 分钟，其他设备的调度时间可能不同。再次运行只读检查，然后按 **Win + L** 看实际锁屏。设置预览可能滞后。此次验证覆盖首次成功刷新，尚未验证连续多日轮换。

### 撤销脚本修复

```powershell
.\Spotlight.ps1 -Action Undo
```

脚本在 `HKCU\Software\SpotlightRendererFix\338387` 下保存 `CreatedVersion`。撤销时核对记录和当前值，保留空键。如果其他工具后来再次写入相同的字符串，脚本无法识别这次同值写入。

### 手动修复

如果电脑限制执行脚本，可在有权限的前提下使用注册表编辑器。先导出最近一级已存在的父键，再定位到下方路径，逐级补齐缺失的子键。

```text
HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager\Renderers\SubscribedContent-338387
```

仅在 `Version` 缺失时，新建名为 `Version` 的**字符串值（REG_SZ）**，数据填 `2`。手动撤销时只删除自己新增的值。手动修复不会生成脚本回退记录。

## 三、故障是怎样定位的

1. **对照账户。** 同一台电脑、同一网络，测试账户可以显示风景图。清空测试账户的组件缓存后，它重新下载了 6 张图，排除了只显示旧图的干扰。
2. **核对系统日志。** 主账户请求得到 HTTP 200，返回 3 条内容。Windows 在匹配显示方式时记录 `0x80070490`，随后校验失败并记录 `0x8007000B`，安排的下载任务为 0。单凭错误码无法诊断本问题。
3. **读取瞬时缓存。** Windows 在不到一秒内清理了失败批次。只读监听发现 3 条内容的显示类型都是 `CDM / LockScreenHotSpots`，本机这条订阅路径需要 `SubscribedContent`。
4. **比较同阶段请求。** 两个账户实际发送的素材和图片格式参数一致。正常账户包含 `rver=2`，主账户缺少该参数。匿名对照请求只改变版本参数，就能获得 3 条兼容内容。
5. **核对本机组件。** 请求生成逻辑读取对应渲染器的 `Version`。测试账户的备份里是字符串 2，主账户缺少相应注册表项。此前重置缓存、重新注册组件和切换锁屏模式后故障仍可复现。
6. **验证修复。** 补回版本后，原生刷新得到 3 组兼容内容，包含 3 张 1920 × 1080 横图和 3 张 1080 × 1920 竖图。系统发布标记变为 1，用户确认锁屏恢复。

## 四、适用范围与反馈

实测为一台 Windows 11 专业版，内部版本 **26300.10251**。注册表行为来自本机验证，后续版本可能变化。没有证据能追溯是谁删除了该项。

原电脑通过直接写入缺失值完成修复。公开脚本随后在 Windows PowerShell 5.1 的独立临时注册表分支测试。运行 `.\Test-Spotlight.ps1` 可验证检查、预演、重复修复、撤销和保护已有值。

欢迎在 [Issues](https://github.com/abyssex/Windows-Spotlight-LockScreen-Fix/issues) 提交其他版本的结果。只需提供系统版本、修复前后的检查字段和实际锁屏现象。请勿上传原始跟踪日志、完整请求链接、账户标识、身份令牌或注册表导出文件。
