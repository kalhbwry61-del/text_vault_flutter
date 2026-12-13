$ErrorActionPreference = 'Stop'

Write-Host 'Preparing Text Vault for Windows...' -ForegroundColor Cyan
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw 'Flutter غير مثبت. ثبّت Flutter SDK وأضفه إلى PATH ثم أعد تشغيل هذا السكربت.'
}

flutter create --platforms=windows .
flutter pub get

$resourceDir = Join-Path $PWD 'windows\runner\resources'
New-Item -ItemType Directory -Force -Path $resourceDir | Out-Null
Copy-Item -Force 'assets\app_icon.ico' (Join-Path $resourceDir 'app_icon.ico')

flutter build windows --release

$exe = Join-Path $PWD 'build\windows\x64\runner\Release\text_vault.exe'
if (-not (Test-Path $exe)) {
  throw 'فشل إنشاء ملف التطبيق.'
}

$desktop = [Environment]::GetFolderPath('Desktop')
$shortcutPath = Join-Path $desktop 'تشفير الملفات النصية.lnk'
$wsh = New-Object -ComObject WScript.Shell
$shortcut = $wsh.CreateShortcut($shortcutPath)
$shortcut.TargetPath = $exe
$shortcut.WorkingDirectory = Split-Path $exe
$shortcut.IconLocation = "$exe,0"
$shortcut.Description = 'تشفير الملفات النصية - Text Vault'
$shortcut.Save()

Write-Host ''
Write-Host 'تم إنشاء التطبيق بنجاح.' -ForegroundColor Green
Write-Host "EXE: $exe"
Write-Host "اختصار سطح المكتب: $shortcutPath"
