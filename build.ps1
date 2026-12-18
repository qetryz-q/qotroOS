# Сборка ISO q'otroOS через WSL (перезагрузка не нужна).
# Использование:
#   .\build.ps1          # полная сборка (когда менялись пакеты)
#   .\build.ps1 -Fast    # быстрая пересборка (~1 мин, когда менялись только конфиги/темы/обои)
param(
    [switch]$Fast
)
$ErrorActionPreference = 'Stop'
$env:WSL_UTF8 = 1
$Distro = 'qotro-builder'

$installed = (wsl -l -q) -replace "`0", '' | ForEach-Object { $_.Trim() }
if ($installed -notcontains $Distro) {
    Write-Host ">>> Устанавливаю сборочный Debian ($Distro) на диск D:"
    New-Item -ItemType Directory -Force 'D:\qotroOS\wsl' | Out-Null
    wsl --install Debian --location 'D:\qotroOS\wsl' --name $Distro --no-launch
}

New-Item -ItemType Directory -Force 'D:\qotroOS\out' | Out-Null
$fastFlag = if ($Fast) { '1' } else { '0' }
wsl -d $Distro -u root --cd "$PSScriptRoot" -- env QOTRO_FAST=$fastFlag bash scripts/build.sh
if ($LASTEXITCODE -ne 0) { throw "Сборка упала (код $LASTEXITCODE). Смотри лог выше." }
