#Requires -RunAsAdministrator
<#
    Setup-RemoteAccess.ps1 — включает OpenSSH Server на Windows и авторизует ключ Mac.
    Запуск на ноуте в PowerShell ОТ ИМЕНИ АДМИНИСТРАТОРА (правый клик -> "Запуск от имени администратора"):

        powershell -NoProfile -ExecutionPolicy Bypass -File .\Setup-RemoteAccess.ps1 -PublicKey "ssh-ed25519 AAAA..."

    Ключ: строка целиком, в кавычках (см. id_ed25519_laptop.pub на Mac).
#>
[CmdletBinding()]
param(
    [string]$PublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHNwYNa31H2FWOtEXGfcPkRAG4+aCkI5IIhtMh2ENI3w hermes@mac->winlaptop",
    # Ограничить входящий SSH одной подсетью, например '192.168.1.0/24'. Пусто = любая сеть.
    [string]$AllowedSubnet = '',
    # Дать SSH-сессии полный админ-токен (нужно для журналов/дампов/драйверов без UAC).
    [switch]$FullAdminToken = $true,
    [int]$Port = 22
)

$ErrorActionPreference = 'Stop'
function Ok($m) { Write-Host "[ok]  $m" -ForegroundColor Green }
function Info($m) { Write-Host "[..]  $m" -ForegroundColor Cyan }

if (-not $PublicKey.StartsWith('ssh-')) { throw 'PublicKey должен начинаться с ssh-ed25519 / ssh-rsa' }

Info 'Устанавливаю OpenSSH Server...'
$cap = Get-WindowsCapability -Online -Name 'OpenSSH.Server*' | Select-Object -First 1
if ($cap.State -ne 'Installed') {
    Add-WindowsCapability -Online -Name $cap.Name | Out-Null
    Ok "установлен $($cap.Name)"
} else { Ok 'OpenSSH Server уже установлен' }

Info 'Настраиваю службу sshd...'
Set-Service -Name sshd -StartupType Automatic
Start-Service sshd
Ok "sshd: $((Get-Service sshd).Status), автозапуск включён"

Info 'Правило фаервола...'
$rule = Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction SilentlyContinue
if (-not $rule) {
    if ($AllowedSubnet) {
        New-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -DisplayName 'OpenSSH Server (ssh)' `
            -Enabled True -Direction Inbound -Protocol TCP -Action Allow -LocalPort $Port -RemoteAddress $AllowedSubnet | Out-Null
        Ok "правило добавлено, доступ только из $AllowedSubnet"
    } else {
        New-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -DisplayName 'OpenSSH Server (ssh)' `
            -Enabled True -Direction Inbound -Protocol TCP -Action Allow -LocalPort $Port | Out-Null
        Ok 'правило добавлено (доступ из любой сети)'
    }
} else {
    Enable-NetFirewallRule -Name 'OpenSSH-Server-In-TCP'
    Ok 'правило уже было, включено'
}

Info 'Шелл по умолчанию для SSH: PowerShell...'
$psShell = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
New-Item -Path 'HKLM:\SOFTWARE\OpenSSH' -Force | Out-Null
New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell -Value $psShell `
    -PropertyType String -Force | Out-Null
Ok "DefaultShell = $psShell"

Info 'Авторизую ключ...'
$me = "$env:USERDOMAIN\$env:USERNAME"
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    # Для админских аккаунтов Windows OpenSSH читает только этот файл, и только он tolerated по ACL.
    $keyFile = Join-Path $env:ProgramData 'ssh\administrators_authorized_keys'
} else {
    $sshDir = Join-Path $env:USERPROFILE '.ssh'
    New-Item -ItemType Directory -Force -Path $sshDir | Out-Null
    $keyFile = Join-Path $sshDir 'authorized_keys'
}
$dir = Split-Path -Parent $keyFile
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$existing = if (Test-Path $keyFile) { Get-Content $keyFile -Raw } else { '' }
if ($existing -notmatch [regex]::Escape(($PublicKey -split ' ')[1])) {
    Add-Content -Path $keyFile -Value $PublicKey.Trim() -Encoding ascii
    Ok "ключ добавлен в $keyFile"
} else { Ok 'ключ уже был в файле' }

if ($isAdmin) {
    Info 'Выставляю ACL на administrators_authorized_keys...'
    icacls $keyFile /inheritance:r | Out-Null
    icacls $keyFile /grant '*S-1-5-32-544:F' '*S-1-5-18:F' | Out-Null
    Ok 'ACL: Administrators + SYSTEM'
}

if ($FullAdminToken) {
    Info 'Полный админ-токен для сетевых/SSH логинов (LocalAccountTokenFilterPolicy)...'
    $p = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
    New-ItemProperty -Path $p -Name LocalAccountTokenFilterPolicy -Value 1 -PropertyType DWord -Force | Out-Null
    Ok 'LocalAccountTokenFilterPolicy = 1'
}

Info 'Перезапускаю sshd...'
Restart-Service sshd
Ok 'sshd перезапущен'

$keyOnly = Join-Path $env:ProgramData 'ssh\sshd_config'
if (Test-Path $keyOnly) {
    $cfg = Get-Content $keyOnly -Raw
    if ($cfg -notmatch '(?m)^\s*PasswordAuthentication\s+no') {
        Add-Content $keyOnly "`nPasswordAuthentication no" -Encoding ascii
        Restart-Service sshd
        Ok 'вход по паролю отключён (остался только ключ)'
    }
}

Write-Host ''
Write-Host '================ ГОТОВО ================' -ForegroundColor Green
Write-Host "Компьютер:  $env:COMPUTERNAME"
Write-Host "Пользователь: $me"
Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
    ForEach-Object { Write-Host "IP:         $($_.IPAddress)  ($($_.InterfaceAlias))" }
Write-Host "Порт SSH:   $Port"
Write-Host ''
Write-Host 'Проверка с Mac:' -ForegroundColor Yellow
Write-Host ("  ssh -i ~/.ssh/id_ed25519_laptop {0}@{1} 'hostname'" -f $env:USERNAME, '<этот IP>')
