# Запуск q'otroOS в отдельном окне QEMU (без перезагрузки ПК).
# Использование:
#   .\run.ps1                 # загрузка live-ISO
#   .\run.ps1 -Memory 4096    # больше памяти
#   .\run.ps1 -Disk           # + виртуальный диск 20 ГБ (D:\qotroOS\vm\disk.qcow2) для будущей установки
param(
    [int]$Memory = 4096,
    [int]$Cpus = 4,
    [switch]$Disk,
    [string]$Iso = ''
)
$ErrorActionPreference = 'Stop'

if (-not $Iso) {
    $latest = Get-ChildItem 'D:\qotroOS\out\*.iso' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($latest) { $Iso = $latest.FullName } else { $Iso = 'D:\qotroOS\out\qotroos-amd64.iso' }
}

$QemuDir = 'C:\Program Files\qemu'
$Qemu = Join-Path $QemuDir 'qemu-system-x86_64w.exe'   # w = без лишнего консольного окна
if (-not (Test-Path $Qemu)) { throw "QEMU не найден в $QemuDir" }
if (-not (Test-Path $Iso))  { throw "ISO не найден: $Iso. Сначала запусти .\build.ps1" }

$bootOrder = if ($Disk) { 'order=cd,menu=on' } else { 'order=d' }
$qargs = @(
    '-name', 'qotroOS',
    '-machine', 'q35',
    # Пробуем аппаратное ускорение Windows (WHPX), если не вышло: программная эмуляция
    '-accel', 'whpx,kernel-irqchip=off',
    '-accel', 'tcg',
    '-m', "$Memory",
    '-smp', "$Cpus",
    '-vga', 'virtio',
    '-usb',
    '-device', 'usb-tablet',
    '-audiodev', 'dsound,id=snd0',
    '-device', 'ich9-intel-hda',
    '-device', 'hda-duplex,audiodev=snd0',
    '-nic', 'user,model=virtio-net-pci',
    '-cdrom', $Iso,
    '-boot', $bootOrder,
    '-serial', 'file:D:\qotroOS\out\serial.log'
)

if ($Disk) {
    $vmDir = 'D:\qotroOS\vm'
    $img = Join-Path $vmDir 'disk.qcow2'
    if (-not (Test-Path $img)) {
        New-Item -ItemType Directory -Force $vmDir | Out-Null
        & (Join-Path $QemuDir 'qemu-img.exe') create -f qcow2 $img 20G | Out-Null
    }
    $qargs += @('-drive', "file=$img,if=virtio,format=qcow2")
}

# PowerShell 5.1 не экранирует аргументы с пробелами сам: оборачиваем в кавычки
$quoted = $qargs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }
Start-Process -FilePath $Qemu -ArgumentList $quoted
Write-Host "q'otroOS запущена в окне QEMU. Ctrl+Alt+G: отпустить мышь/клавиатуру."
