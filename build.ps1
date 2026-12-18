# Сборка ISO q'otroOS через WSL (перезагрузка не нужна).
# Использование:
#   .\build.ps1                      # полная сборка (когда менялись пакеты)
#   .\build.ps1 -Fast                # быстрая пересборка (когда менялись только конфиги/темы/обои)
#   .\build.ps1 -OutDir D:\iso       # куда положить ISO (по умолчанию .\out в репозитории)
#   .\build.ps1 -Mirror http://deb.debian.org/debian/ -Timezone Europe/Stockholm
#
# -Fast сам переключится на полную сборку, если изменились auto/, списки пакетов или VERSION.
param(
    [switch]$Fast,
    [string]$OutDir = (Join-Path $PSScriptRoot 'out'),
    [string]$WslDir = (Join-Path $env:USERPROFILE 'qotroOS-wsl'),
    [string]$Mirror = '',
    [string]$Timezone = ''
)
$ErrorActionPreference = 'Stop'
$env:WSL_UTF8 = 1
$Distro = 'qotro-builder'

$installed = (wsl -l -q) -replace "`0", '' | ForEach-Object { $_.Trim() }
if ($installed -notcontains $Distro) {
    Write-Host ">>> Устанавливаю сборочный Debian ($Distro) в $WslDir"
    New-Item -ItemType Directory -Force $WslDir | Out-Null
    wsl --install Debian --location $WslDir --name $Distro --no-launch
    if ($LASTEXITCODE -ne 0) { throw "Не удалось установить WSL-дистрибутив $Distro (код $LASTEXITCODE)." }
}

New-Item -ItemType Directory -Force $OutDir | Out-Null
# WSL видит Windows-пути через /mnt/...: переводим путь вывода
$OutWsl = (wsl -d $Distro -u root -- wslpath -a $OutDir) -replace "`0", '' | ForEach-Object { $_.Trim() }
if ($LASTEXITCODE -ne 0 -or -not $OutWsl) { throw "Не удалось преобразовать путь $OutDir для WSL." }

$envArgs = @("QOTRO_FAST=$(if ($Fast) { '1' } else { '0' })", "QOTRO_OUT=$OutWsl")
if ($Mirror)   { $envArgs += "QOTRO_MIRROR=$Mirror" }
if ($Timezone) { $envArgs += "QOTRO_TIMEZONE=$Timezone" }

wsl -d $Distro -u root --cd "$PSScriptRoot" -- env @envArgs bash scripts/build.sh
if ($LASTEXITCODE -ne 0) { throw "Сборка упала (код $LASTEXITCODE). Смотри лог выше." }
Write-Host "Готово. ISO лежит в: $OutDir"
