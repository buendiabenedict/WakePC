param(
    [Parameter(Mandatory = $true)]
    [string]$ExePath,

    [int]$Port = 47821,

    [string]$InstallDirectory = 'C:\Program Files\WakePC'
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $ExePath)) {
    throw "Executable not found: $ExePath"
}

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script as Administrator.'
}

if (-not (Test-Path -LiteralPath $InstallDirectory)) {
    New-Item -ItemType Directory -Path $InstallDirectory | Out-Null
}

Copy-Item -LiteralPath $ExePath -Destination (Join-Path $InstallDirectory 'WakePcStatus.exe') -Force

$serviceName = 'WakePcStatus'
$exe = Join-Path $InstallDirectory 'WakePcStatus.exe'
$binaryPath = '"{0}"' -f $exe

$existing = Get-Service -Name $serviceName -ErrorAction SilentlyContinue
if ($existing) {
    if ($existing.Status -ne 'Stopped') {
        Stop-Service -Name $serviceName -Force
    }
    & sc.exe delete $serviceName | Out-Null
    Start-Sleep -Seconds 1
}

New-Service -Name $serviceName -BinaryPathName $binaryPath -StartupType Automatic | Out-Null
Set-Service -Name $serviceName -StartupType Automatic
Start-Service -Name $serviceName
Start-Sleep -Seconds 2

$service = Get-Service -Name $serviceName
if ($service.Status -ne 'Running') {
    throw "The service did not start. Check the Event Log and run $exe manually."
}

$ruleName = "WakePC Status TCP $Port"
$existingRule = Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue
if ($existingRule) {
    Set-NetFirewallRule -DisplayName $ruleName -Enabled True -Direction Inbound -Action Allow -Profile Private -RemoteAddress LocalSubnet
} else {
    New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Protocol TCP -LocalPort $Port -Action Allow -Profile Private -RemoteAddress LocalSubnet | Out-Null
}

$ok = Test-NetConnection -ComputerName localhost -Port $Port -InformationLevel Quiet -WarningAction SilentlyContinue
if (-not $ok) {
    throw "The service is running but TCP port $Port is not accepting connections locally."
}

Write-Host "WakePC status service installed and running on port $Port."
Write-Host "Use the wired Ethernet IPv4 address and MAC address in the app."
Write-Host ''
Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } |
    Select-Object Name, InterfaceDescription, MacAddress |
    Format-Table -AutoSize
Write-Host ''
Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object { $_.IPAddress -notlike '127.*' } |
    Select-Object InterfaceAlias, IPAddress, PrefixLength |
    Format-Table -AutoSize
