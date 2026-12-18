# q'otroOS

Кастомная Linux-ОС на базе **Debian 13 "trixie"** с настроенным **KDE Plasma 6**, фирменным брендингом, графическим установщиком **Calamares** и поддержкой запуска как в отдельном окне QEMU (без перезагрузки ПК), так и на реальном железе (BIOS + UEFI).

## Быстрый старт (Windows PowerShell)

```powershell
# Полная сборка ISO (когда менялись пакеты) -> D:\qotroOS\out\qotroos-amd64.iso
powershell -ExecutionPolicy Bypass -File .\build.ps1

# Быстрая пересборка (~1 мин, когда менялись только конфиги/темы/обои)
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Fast

# Запуск Live ISO в окне QEMU (4 ядра, 4 ГБ ОЗУ, virtio GPU, звук)
powershell -ExecutionPolicy Bypass -File .\run.ps1

# Запуск с виртуальным диском 20 ГБ (D:\qotroOS\vm\disk.qcow2) для установки через Calamares
powershell -ExecutionPolicy Bypass -File .\run.ps1 -Disk
```

## Что внутри
- **База:** Debian 13 (`trixie`), сжатие `squashfs` на `zstd` (level 3), гибридный образ BIOS + UEFI Secure Boot.
- **Рабочий стол:** KDE Plasma 6 (`BreezeDark` + акцент `#3daee9`, иконки `Papirus-Dark`, шрифты `Noto Sans` / `JetBrains Mono`), плавающая нижняя панель, анимации KWin (**Wobbly Windows**, **Fall Apart**, **Blur**, **Slide**), кастомный Konsole, Firefox ESR.
- **Брендинг:** иконка из `Icon.png` (генерируется через `scripts/make-assets.ps1`) на кнопке «Пуск» и в *About This System*, абстрактные тёмные обои и фон загрузчика `splash.png`.
- **Локаль:** английский по умолчанию (`en_US.UTF-8`), переключение раскладки `us/ru` по `Alt+Shift`.
- **Установка и железо:** графический установщик Calamares (с дуалбутом `os-prober` + `GRUB_DISTRIBUTOR="q'otroOS"`), прошивки для AMD Radeon Vega, Realtek 8821CE Wi-Fi/BT, Intel Wi-Fi.
- **CLI-утилита:** `qotro` (`help`, `version`, `info`, `net`, `update`, `install`).

## Структура проекта

```
Icon.png                                      исходная иконка системы
auto/config                                   параметры live-build (trixie, zstd, ядро, зеркало)
config/package-lists/qotro.list.chroot        базовые CLI-пакеты и live-boot
config/package-lists/qotro-desktop.list.chroot KDE Plasma 6, Firefox, Calamares, прошивки
config/includes.chroot/                       файлы, попадающие в корень ОС
  etc/skel/.config/                           конфиги KDE (kdeglobals, kwinrc, kxkbrc, konsolerc)
  etc/sddm.conf.d/                            тема экрана входа SDDM
  etc/default/grub.d/qotro.cfg                настройки GRUB (os-prober, имя q'otroOS)
  etc/xdg/kcm-about-distrorc                  брендинг About This System
  etc/xdg/autostart/qotro-kde-firstboot.desktop  первичная настройка Plasma 6 при первом входе
  usr/local/bin/qotro                         системная CLI-утилита
  usr/local/bin/qotro-kde-firstboot           применение обоев, плавающей панели и иконки Q
  usr/share/applications/install-qotroos.desktop  ярлык Calamares
  usr/share/backgrounds/qotro/                обои рабочего стола и SDDM
  usr/share/qotro/                            логотипы и иконки
config/hooks/normal/0500-qotro-branding.hook.chroot  брендинг os-release, Calamares, кэш иконок
config/bootloaders-overrides/                 настройки Syslinux / GRUB и splash.png
scripts/build.sh                              сборка внутри WSL (полная и FAST=1)
scripts/make-assets.ps1                       генерация обоев, splash и иконок из Icon.png
build.ps1 / run.ps1                           запуск сборки и QEMU из Windows
```
