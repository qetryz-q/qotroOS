# Запуск q'otroOS в отдельном окне QEMU (без перезагрузки ПК).
# Использование:
#   .\run.ps1                          # загрузка последнего ISO из <база>\out
#   .\run.ps1 -Memory 8192 -Cpus 6     # больше ресурсов
#   .\run.ps1 -Disk                    # + виртуальный диск 20 ГБ (<база>\vm\disk.qcow2) для установки
#   .\run.ps1 -QemuDir 'E:\qemu'       # если QEMU установлен не в стандартное место
param(
    [int]$Memory = 4096,
    [int]$Cpus = 4,
    [switch]$Disk,
    [string]$Iso = '',
    [string]$HomeDir = '',
    [string]$OutDir = '',
    [string]$VmDir = '',
    [string]$QemuDir = ''
)
$ErrorActionPreference = 'Stop'

# Базовая папка для сборки, ISO и виртуальной машины.
# Приоритет: -HomeDir, переменная QOTRO_HOME, D:\qotroOS (если есть диск D:), папка репозитория.
function Resolve-QotroHome([string]$Explicit) {
    if ($Explicit) { return $Explicit }
    if ($env:QOTRO_HOME) { return $env:QOTRO_HOME }
    if (Test-Path 'D:\') { return 'D:\qotroOS' }
    return $PSScriptRoot
}
$Home_ = Resolve-QotroHome $HomeDir
if (-not $OutDir) { $OutDir = Join-Path $Home_ 'out' }
if (-not $VmDir) { $VmDir = Join-Path $Home_ 'vm' }

# Ищем каталог QEMU: сначала явный параметр, потом стандартные места установки
if (-not $QemuDir) {
    $candidates = @('C:\Program Files\qemu', 'C:\Program Files (x86)\qemu')
    $QemuDir = $candidates | Where-Object { Test-Path (Join-Path $_ 'qemu-system-x86_64w.exe') } | Select-Object -First 1
}
if (-not $QemuDir) { throw 'QEMU не найден. Установи QEMU для Windows или укажи путь: -QemuDir "C:\путь\к\qemu"' }

$Qemu = Join-Path $QemuDir 'qemu-system-x86_64w.exe'   # w = без лишнего консольного окна
if (-not (Test-Path $Qemu)) { throw "QEMU не найден: $Qemu" }

if (-not $Iso) {
    $latest = Get-ChildItem (Join-Path $OutDir '*.iso') -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($latest) { $Iso = $latest.FullName }
}
if (-not $Iso -or -not (Test-Path $Iso)) { throw "ISO не найден в $OutDir. Сначала запусти .\build.ps1" }

New-Item -ItemType Directory -Force $OutDir | Out-Null
$SerialLog = Join-Path $OutDir 'serial.log'
$bootOrder = if ($Disk) { 'order=cd,menu=on' } else { 'order=d' }
$qargs = @(
    '-name', 'qotroOS',
    '-machine', 'q35',
    # Пробуем аппаратное ускорение Windows (WHPX), если не вышло: программная эмуляция
    '-accel', 'whpx,kernel-irqchip=off',
    '-accel', 'tcg',
    '-m', "$Memory",
    '-smp', "$Cpus",
    '-device', 'virtio-vga,xres=1280,yres=800',
    '-usb',
    '-device', 'usb-tablet',
    '-audiodev', 'dsound,id=snd0',
    '-device', 'ich9-intel-hda',
    '-device', 'hda-duplex,audiodev=snd0',
    '-nic', 'user,model=virtio-net-pci',
    '-cdrom', $Iso,
    '-boot', $bootOrder,
    '-serial', "file:$SerialLog"
)

if ($Disk) {
    New-Item -ItemType Directory -Force $VmDir | Out-Null
    $img = Join-Path $VmDir 'disk.qcow2'
    if (-not (Test-Path $img)) {
        & (Join-Path $QemuDir 'qemu-img.exe') create -f qcow2 $img 20G | Out-Null
    }
    $qargs += @('-drive', "file=$img,if=virtio,format=qcow2")
}

# PowerShell 5.1 не экранирует аргументы с пробелами сам: оборачиваем в кавычки
$quoted = $qargs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
Start-Process -FilePath $Qemu -ArgumentList $quoted
Write-Host "q'otroOS запущена в окне QEMU. Ctrl+Alt+G: отпустить мышь/клавиатуру. Лог serial: $SerialLog"
