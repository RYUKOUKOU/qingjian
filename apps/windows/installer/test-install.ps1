# 仅在隔离的 Windows CI runner 上安装、重装和卸载，核对列表与用户数据保留。
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$setup = @(Get-ChildItem (Join-Path $repo 'target\installer\*setup.exe'))
if ($setup.Count -ne 1) { throw 'Expected exactly one installer' }
$installDir = Join-Path $env:ProgramFiles 'Qingjian'
$uninstaller = Join-Path $installDir 'unins000.exe'
$marker = Join-Path $installDir 'offline-install.ini'
$userDir = Join-Path $env:APPDATA 'Qingjian'
New-Item -ItemType Directory -Path $userDir -Force | Out-Null
$sentinel = Join-Path $userDir 'installer-regression.txt'
$oldIcons = @(
    (Join-Path $installDir 'qingjian.ico'),
    (Join-Path $env:ProgramData 'Qingjian\qingjian.ico')
)
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class QingjianIconCheck {
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern uint ExtractIconEx(string path, int index, IntPtr large, IntPtr small, uint count);
}
'@
Set-Content $sentinel 'preserve-user-data' -Encoding ascii
function Assert-NoUninstallEntry {
    $key = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{A7E3C1F2-5B94-4D6A-9C0E-2F8B1D3A6E70}_is1'
    foreach ($view in @([Microsoft.Win32.RegistryView]::Registry64, [Microsoft.Win32.RegistryView]::Registry32)) {
        foreach ($hive in @([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryHive]::CurrentUser)) {
            $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey($hive, $view)
            try {
                $entry = $root.OpenSubKey($key)
                if ($entry) { $entry.Dispose(); throw 'Unexpected uninstall-list registration' }
            } finally { $root.Dispose() }
        }
    }
}
for ($attempt = 1; $attempt -le 3; $attempt++) {
    $log = Join-Path $env:RUNNER_TEMP "qingjian-install-$attempt.log"
    $process = Start-Process $setup[0].FullName -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/LOG=`"$log`"" -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "Installation failed: $($process.ExitCode)" }
    if (!(Test-Path $uninstaller) -or !(Test-Path $marker)) { throw 'Missing uninstaller or version marker' }
    Assert-NoUninstallEntry
    $server = Get-Item (Join-Path $installDir 'ChineseInputMethod.exe')
    if ($server.VersionInfo.FileDescription -ne 'Windows Chinese Input Method (Qingjian)' -or
        $server.VersionInfo.ProductName -ne 'Qingjian') {
        throw 'Unexpected Windows process description or product name'
    }
    foreach ($exe in @($server.FullName, (Join-Path $installDir 'ChineseInputMethodSettings.exe'))) {
        # -1 + null output arrays queries the number of icon groups, not the shell fallback.
        if (!(Test-Path $exe) -or [QingjianIconCheck]::ExtractIconEx($exe, -1, [IntPtr]::Zero, [IntPtr]::Zero, 0) -ne 0) {
            throw "Expected Windows fallback icon for $exe"
        }
    }
    foreach ($icon in $oldIcons) {
        if (Test-Path $icon) { throw "Legacy branded icon remains at $icon" }
    }
    foreach ($name in @('qingjian-server.exe', 'qingjian-settings.exe', 'qingjian-clipboard.exe', 'qingjian-settings-legacy.exe')) {
        if (Test-Path (Join-Path $installDir $name)) { throw "Unexpected bundled executable: $name" }
    }
    if ($attempt -eq 1) {
        # 模拟旧英文文件名版本，验证目录识别和迁移清理。
        Move-Item $server.FullName (Join-Path $installDir 'qingjian-server.exe')
        Move-Item (Join-Path $installDir 'ChineseInputMethodSettings.exe') (Join-Path $installDir 'qingjian-settings.exe')
        # 模拟从使用旧款图标的版本升级，不应保留已弃用文件。
        foreach ($icon in $oldIcons) {
            New-Item -ItemType Directory -Path (Split-Path $icon -Parent) -Force | Out-Null
            Set-Content -LiteralPath $icon -Value 'legacy icon sentinel' -Encoding ascii
        }
        # 模拟旧安装器留下的同目录条目，重装必须清除。
        foreach ($view in @([Microsoft.Win32.RegistryView]::Registry64, [Microsoft.Win32.RegistryView]::Registry32)) {
            $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $view)
            try {
                $entry = $root.CreateSubKey('Software\Microsoft\Windows\CurrentVersion\Uninstall\{A7E3C1F2-5B94-4D6A-9C0E-2F8B1D3A6E70}_is1')
                try { $entry.SetValue('InstallLocation', $installDir) } finally { $entry.Dispose() }
            } finally { $root.Dispose() }
        }
    }
    if ($attempt -ge 2 -and !(Select-String -Path $log -Pattern '安装目录发现旧版' -Encoding UTF8 -Quiet)) { throw 'Reinstall did not detect existing Server' }
}
$process = Start-Process $uninstaller -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -Wait -PassThru
if ($process.ExitCode -ne 0) { throw "Uninstallation failed: $($process.ExitCode)" }
Assert-NoUninstallEntry
if (Test-Path (Join-Path $installDir 'ChineseInputMethod.exe')) { throw 'Server survived uninstallation' }
if ((Get-Content $sentinel -Raw).Trim() -ne 'preserve-user-data') { throw 'User data changed' }
Write-Host 'PASS: installation, directory-based reinstall, hidden app entry, uninstallation, user-data preservation'
