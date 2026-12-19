# Тестовый прогон q'otroOS на Windows-ПК.
# Делает: проверку окружения -> тесты скриптов (через WSL, если есть) -> сборку ISO ->
# загрузку в QEMU -> скриншоты -> проверку загрузки по serial-логу -> zip-отчёт на рабочем столе.
#
# Запуск: двойной клик по Test-QotroOS.cmd (или PowerShell).
#   -RepoDir  путь к репозиторию qotroOS (по умолчанию ищется автоматически)
#   -HomeDir  базовая папка для out\, vm\, wsl\ (как в build.ps1)
#   -SkipBuild  не собирать, а взять последний ISO из out\
#   -Fast       быстрая пересборка (если пакеты не менялись)
#   -BootWaitSec сколько секунд ждать загрузку (по умолчанию 240)
param(
    [string]$RepoDir = '',
    [string]$HomeDir = '',
    [switch]$SkipBuild,
    [switch]$Fast,
    [int]$BootWaitSec = 240
)
$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
$OutputEncoding = [System.Text.Encoding]::UTF8
$StartTime = Get-Date

# ---------- Общие функции ----------
$Desktop = [Environment]::GetFolderPath('Desktop')
$Stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$ResDir = Join-Path $Desktop "QotroOS-Test-$Stamp"
New-Item -ItemType Directory -Force $ResDir | Out-Null
$LogFile = Join-Path $ResDir 'test.log'
$Results = New-Object System.Collections.ArrayList

function Write-Log([string]$Text) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $Text
    Write-Host $line
    Add-Content -Path $LogFile -Value $line -Encoding UTF8
}

function Add-Result([string]$Name, [string]$Status, [string]$Detail = '') {
    [void]$Results.Add([pscustomobject]@{ Name = $Name; Status = $Status; Detail = $Detail })
    Write-Log ("{0,-28} {1}  {2}" -f $Name, $Status, $Detail)
}

# ---------- 1. Репозиторий ----------
if (-not $RepoDir) { $RepoDir = $env:QOTRO_REPO }
if (-not $RepoDir) {
    $candidates = @($PSScriptRoot, (Join-Path $Desktop 'qotroOS'), (Join-Path $env:USERPROFILE 'qotroOS'))
    $RepoDir = $candidates | Where-Object { Test-Path (Join-Path $_ 'build.ps1') } | Select-Object -First 1
}
if (-not $RepoDir -or -not (Test-Path (Join-Path $RepoDir 'build.ps1'))) {
    Write-Host 'Не нашёл репозиторий qotroOS (папку с build.ps1).'
    $typed = Read-Host 'Введи путь к папке репозитория, например C:\Users\Michelle\qotroOS'
    if ($typed) { $RepoDir = $typed.Trim('"') }
}
if (-not $RepoDir -or -not (Test-Path (Join-Path $RepoDir 'build.ps1'))) {
    Write-Host 'Репозиторий не найден. Запусти так: .\Test-QotroOS.ps1 -RepoDir "C:\путь\к\qotroOS"'
    Read-Host 'Нажми Enter для выхода'
    exit 1
}
Write-Log "Репозиторий: $RepoDir"
Write-Log "Отчёт: $ResDir"

# Базовая папка (логика та же, что в build.ps1/run.ps1)
function Resolve-QotroHome([string]$Explicit) {
    if ($Explicit) { return $Explicit }
    if ($env:QOTRO_HOME) { return $env:QOTRO_HOME }
    if (Test-Path 'D:\') { return 'D:\qotroOS' }
    return $RepoDir
}
$Base = Resolve-QotroHome $HomeDir
$OutDir = Join-Path $Base 'out'
$VmDir = Join-Path $Base 'vm'
Write-Log "Базовая папка: $Base"

# ---------- 2. Окружение ----------
$os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
if ($os) { Add-Result 'Windows' 'INFO' "$($os.Caption) $($os.Version)" }
Add-Result 'PowerShell' 'INFO' "$($PSVersionTable.PSVersion)"
Get-PSDrive -PSProvider FileSystem | ForEach-Object {
    Add-Result "Диск $($_.Name):" 'INFO' ("свободно {0} ГБ" -f [math]::Round($_.Free / 1GB, 1))
}
$gitHead = ''
try { $gitHead = (git -C $RepoDir rev-parse --short HEAD 2>$null) } catch {}
Add-Result 'Коммит' 'INFO' ($(if ($gitHead) { $gitHead } else { 'git не найден' }))

$hasWsl = [bool](Get-Command wsl -ErrorAction SilentlyContinue)
Add-Result 'WSL' $(if ($hasWsl) { 'OK' } else { 'FAIL' }) $(if ($hasWsl) { 'найден' } else { 'нужен для сборки' })

$QemuDir = @('C:\Program Files\qemu', 'C:\Program Files (x86)\qemu') |
    Where-Object { Test-Path (Join-Path $_ 'qemu-system-x86_64w.exe') } | Select-Object -First 1
if (-not $QemuDir) { $QemuDir = Read-Host 'QEMU не найден. Введи папку, где лежит qemu-system-x86_64w.exe (или Enter, чтобы пропустить загрузку)' }
$QemuOk = $QemuDir -and (Test-Path (Join-Path $QemuDir 'qemu-system-x86_64w.exe'))
Add-Result 'QEMU' $(if ($QemuOk) { 'OK' } else { 'FAIL' }) $(if ($QemuOk) { $QemuDir } else { 'загрузка будет пропущена' })

# ---------- 3. Тесты скриптов через WSL ----------
$wslList = @()
if ($hasWsl) { $wslList = (wsl -l -q 2>$null) -replace "`0", '' | ForEach-Object { $_.Trim() } }
if ($hasWsl -and ($wslList -contains 'qotro-builder') -and (Test-Path $RepoDir)) {
    try {
        $wslRepo = (wsl -d qotro-builder -- wslpath -a (($RepoDir) -replace '\\', '/') 2>$null) -replace "`0", '' | ForEach-Object { $_.Trim() }
        $shellOut = wsl -d qotro-builder -- bash -c "cd '$wslRepo' && bash tests/test-qotro.sh" 2>&1
        $shellRc = $LASTEXITCODE
        $shellOut | Out-File (Join-Path $ResDir 'tests-qotro.txt') -Encoding UTF8
        Add-Result 'Тесты CLI (WSL)' $(if ($shellRc -eq 0) { 'PASS' } else { 'FAIL' }) "код $shellRc"
    } catch {
        Add-Result 'Тесты CLI (WSL)' 'FAIL' $_.Exception.Message
    }
} else {
    Add-Result 'Тесты CLI (WSL)' 'SKIP' 'нет дистрибутива qotro-builder (он появляется после первой сборки)'
}

# ---------- 4. Сборка ISO ----------
if (-not $SkipBuild) {
    Write-Log 'Запускаю сборку ISO (долго, 30-90 минут при первой сборке)...'
    $buildArgs = @{ HomeDir = $Base }
    $buildOk = $false
    # build.ps1 пишет в stderr (wsl, предупреждения); при Stop PowerShell 5.1 превращает это в исключение
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    if ($Fast) { $buildArgs['Fast'] = $true }
    $buildLog = Join-Path $ResDir 'build.log'
    try {
        & (Join-Path $RepoDir 'build.ps1') @buildArgs 2>&1 | Tee-Object -FilePath $buildLog | Out-Null
        $buildOk = $true
        Add-Result 'Сборка build.ps1' 'PASS' ''   # build.ps1 сам бросает исключение при ошибке
    } catch {
        Add-Result 'Сборка build.ps1' 'FAIL' $_.Exception.Message
    } finally {
        $ErrorActionPreference = $prevEap
    }
} else {
    Add-Result 'Сборка build.ps1' 'SKIP' '-SkipBuild'
}

$buildFailed = (-not $SkipBuild) -and (-not $buildOk)
$isoAll = Get-ChildItem (Join-Path $OutDir '*.iso') -ErrorAction SilentlyContinue
if (-not $SkipBuild) {
    # Берём только ISO, созданный этим запуском: старые образы не принимаем за новые
    $isoAll = $isoAll | Where-Object { $_.LastWriteTime -ge $StartTime }
}
$iso = $isoAll | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($buildFailed) {
    $iso = $null
    Add-Result 'ISO' 'FAIL' 'сборка не удалась, старый ISO не используется'
}
if ($iso) {
    $sizeMb = [math]::Round($iso.Length / 1MB)
    $isoOk = $sizeMb -ge 300
    Add-Result 'ISO' $(if ($isoOk) { 'PASS' } else { 'FAIL' }) "$($iso.Name), $sizeMb МБ"
} elseif (-not $buildFailed) {
    Add-Result 'ISO' 'FAIL' "не найден в $OutDir"
    $iso = $null
}

# ---------- 5. Загрузка в QEMU ----------
$bootOk = $false
if ($iso -and $QemuOk) {
    $serialLog = Join-Path $ResDir 'serial.log'
    $qmpPort = 4444
    $qemu = Join-Path $QemuDir 'qemu-system-x86_64w.exe'
    $qargs = @(
        '-name', 'qotroOS-test',
        '-machine', 'q35',
        '-accel', 'whpx,kernel-irqchip=off',
        '-accel', 'tcg',
        '-m', '4096', '-smp', '4',
        '-device', 'virtio-vga,xres=1280,yres=800', '-usb', '-device', 'usb-tablet',
        '-audiodev', 'dsound,id=snd0', '-device', 'ich9-intel-hda', '-device', 'hda-duplex,audiodev=snd0',
        '-nic', 'user,model=virtio-net-pci',
        '-cdrom', $iso.FullName,
        '-boot', 'order=d',
        '-serial', "file:$serialLog",
        '-qmp', "tcp:127.0.0.1:${qmpPort},server,nowait"
    )
    $quoted = $qargs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
    Write-Log 'Запускаю QEMU (откроется окно, не закрывай его до конца теста)...'
    $proc = Start-Process -FilePath $qemu -ArgumentList $quoted -PassThru

    function Invoke-Qmp([string]$Command, $Arguments = $null) {
        $client = New-Object System.Net.Sockets.TcpClient
        for ($i = 0; $i -lt 30 -and -not $client.Connected; $i++) {
            try { $client.Connect('127.0.0.1', $qmpPort) } catch { Start-Sleep -Seconds 1; $client = New-Object System.Net.Sockets.TcpClient }
        }
        if (-not $client.Connected) { return 'no-connection' }
        try {
            $client.ReceiveTimeout = 20000
            $stream = $client.GetStream()
            $reader = New-Object System.IO.StreamReader($stream)
            $writer = New-Object System.IO.StreamWriter($stream)
            $writer.AutoFlush = $true
            [void]$reader.ReadLine()
            $writer.WriteLine('{"execute":"qmp_capabilities"}')
            [void]$reader.ReadLine()
            $req = @{ execute = $Command }
            if ($Arguments) { $req['arguments'] = $Arguments }
            $writer.WriteLine((ConvertTo-Json -InputObject $req -Compress))
            $resp = 'no-response'
            while ($true) {
                $line = $reader.ReadLine()
                if ($null -eq $line) { break }
                if ($line -match '"return"|"error"') { $resp = $line; break }
            }
            return $resp
        } catch {
            return "exception: $($_.Exception.Message)"
        } finally {
            $client.Close()
        }
    }

    # Скриншот через QMP: сначала PNG (новые версии QEMU), иначе PPM
    function Save-Screen([string]$Name) {
        $png = Join-Path $ResDir "$Name.png"
        $r = Invoke-Qmp 'screendump' @{ filename = $png; format = 'png' }
        if ($r -match '"error"') {
            $ppm = Join-Path $ResDir "$Name.ppm"
            $r = Invoke-Qmp 'screendump' @{ filename = $ppm }
            return "ppm: $r"
        }
        return "png: $r"
    }

    $t0 = Get-Date
    Start-Sleep -Seconds 90
    Write-Log ("Скриншот 1: " + (Save-Screen 'screen-1-early'))
    $bootSeen = $false
    while (((Get-Date) - $t0).TotalSeconds -lt $BootWaitSec) {
        if (Test-Path $serialLog) {
            $txt = Get-Content $serialLog -Raw -ErrorAction SilentlyContinue
            if ($txt -match 'login:') { $bootSeen = $true; break }
        }
        Start-Sleep -Seconds 5
    }
    Start-Sleep -Seconds 60
    Write-Log ("Скриншот 2: " + (Save-Screen 'screen-2-desktop'))

    # Остановка ВМ
    [void](Invoke-Qmp 'quit')
    Start-Sleep -Seconds 5
    if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }

    if (Test-Path $serialLog) {
        $serial = Get-Content $serialLog -Raw
        $panic = $serial -match 'Kernel panic'
        $qotroSeen = $serial -match "q'otroOS"
        $failed = ([regex]::Matches($serial, 'Failed to start')).Count
        Add-Result 'Загрузка: login' $(if ($bootSeen) { 'PASS' } else { 'FAIL' }) "приглашение входа в serial-логе: $bootSeen"
        Add-Result 'Загрузка: q''otroOS' $(if ($qotroSeen) { 'PASS' } else { 'FAIL' }) 'брендинг виден в логе'
        Add-Result 'Kernel panic' $(if ($panic) { 'FAIL' } else { 'PASS' }) ''
        Add-Result 'systemd: Failed to start' $(if ($failed -eq 0) { 'PASS' } else { 'WARN' }) "$failed строк"
        $bootOk = $bootSeen -and -not $panic
        $serial -split "`n" | Where-Object { $_ -match 'Failed to start|error|Error' } | Select-Object -First 40 |
            Out-File (Join-Path $ResDir 'serial-errors.txt') -Encoding UTF8
    } else {
        Add-Result 'Загрузка' 'FAIL' 'serial.log не создан: QEMU не запустился'
    }
} else {
    Add-Result 'Загрузка в QEMU' 'SKIP' 'нет ISO или QEMU'
}

# ---------- 6. Итог ----------
$pass = @($Results | Where-Object Status -eq 'PASS').Count
$fail = @($Results | Where-Object Status -eq 'FAIL').Count
$summary = "ИТОГ: PASS=$pass FAIL=$fail (запуск $Stamp, коммит $gitHead)"
Write-Log $summary
$Results | Format-Table -AutoSize | Out-String | Out-File (Join-Path $ResDir 'summary.txt') -Encoding UTF8
Add-Content -Path (Join-Path $ResDir 'summary.txt') -Value $summary -Encoding UTF8

$zip = "$ResDir.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path (Join-Path $ResDir '*') -DestinationPath $zip -Force
Write-Host ''
Write-Host "Готово. Пришли мне этот файл: $zip"
Write-Host "Папка с результатами: $ResDir"
