# q'otroOS

Кастомная Linux-ОС на базе **Debian 13 «trixie»** с **KDE Plasma 6**, фирменным брендингом, графическим установщиком **Calamares** и запуском как в окне QEMU, так и на реальном железе (BIOS).

Текущая версия: см. файл [`VERSION`](VERSION).

> **Статус:** ранняя версия (0.x). Сборка и базовый запуск работают, но проект не готов для повседневного использования. Известные ограничения — в разделе [Известные ограничения](#известные-ограничения).

## Быстрый старт (Windows PowerShell)

Все команды запускаются из корня репозитория.

```powershell
# Полная сборка ISO (когда менялись пакеты) -> .\out\qotroos-amd64.iso
powershell -ExecutionPolicy Bypass -File .\build.ps1

# Быстрая пересборка (только конфиги, брендинг, обои). Если изменились пакеты или auto/ —
# скрипт сам выполнит полную сборку
powershell -ExecutionPolicy Bypass -File .\build.ps1 -Fast

# Базовая папка (out\, vm\, wsl\) и зеркало Debian. Например, ближайшее зеркало:
powershell -ExecutionPolicy Bypass -File .\build.ps1 -HomeDir D:\qotroOS -Mirror http://ftp.ru.debian.org/debian/ -Timezone Europe/Stockholm

# Запуск Live ISO в окне QEMU (4 ядра, 4 ГБ ОЗУ, virtio GPU, звук)
powershell -ExecutionPolicy Bypass -File .\run.ps1

# Запуск с виртуальным диском 20 ГБ (.\vm\disk.qcow2) для установки через Calamares
powershell -ExecutionPolicy Bypass -File .\run.ps1 -Disk

# Если QEMU установлен не в C:\Program Files\qemu
powershell -ExecutionPolicy Bypass -File .\run.ps1 -QemuDir 'E:\qemu'
```

**Где лежат файлы.** Все большие файлы (WSL-дистрибутив, ISO, виртуальный диск) идут в одну базовую папку. Она выбирается так:
1. параметр `-HomeDir`;
2. переменная окружения `QOTRO_HOME`;
3. `D:\qotroOS`, если есть диск D:;
4. папка репозитория.

Внутри: `out\` (ISO и логи), `vm\` (диск ВМ), `wsl\` (WSL-дистрибутив). Если диск C: почти заполнен, задайте базу явно, например `-HomeDir D:\qotroOS`.

Для сборки нужен WSL2. Для `run.ps1` нужен QEMU для Windows. Лог последней загрузки в QEMU пишется в `out\serial.log` базовой папки.

## Сборка без Windows

На Debian/Ubuntu от root:

```bash
bash scripts/build.sh                      # полная сборка, ISO -> ./out/
QOTRO_FAST=1 bash scripts/build.sh         # быстрая пересборка
QOTRO_MIRROR=http://ftp.de.debian.org/debian/ QOTRO_TIMEZONE=Europe/Berlin bash scripts/build.sh
```

Переменные окружения:

| Переменная | По умолчанию | Назначение |
|---|---|---|
| `QOTRO_FAST` | `0` | `1` — быстрая пересборка; при изменении `auto/`, списков пакетов или `VERSION` автоматически делается полная |
| `QOTRO_OUT` | `<репозиторий>/out` | куда сохранить ISO (в Windows задаётся через `build.ps1 -HomeDir`) |
| `QOTRO_MIRROR` | `http://deb.debian.org/debian/` | зеркало Debian для сборки и для live-системы (в Windows: `build.ps1 -Mirror`) |
| `QOTRO_TIMEZONE` | `Etc/UTC` | часовой пояс live-сессии |
| `QOTRO_LOCALE` | `en_US.UTF-8` | локаль live-сессии |

## Тесты и проверки

```bash
bash tests/test-qotro.sh      # юнит-тесты CLI qotro (не требуют root)
```

В CI (`.github/workflows/ci.yml`) запускаются ShellCheck для shell-скриптов, тесты CLI и PSScriptAnalyzer для PowerShell-скриптов.

## Что внутри

- **База:** Debian 13 (`trixie`), сжатие `squashfs` на `zstd` (level 3), гибридный ISO для BIOS и UEFI (без Secure Boot — см. ниже).
- **Рабочий стол:** KDE Plasma 6, светлая классическая схема `QotroLuna` (синяя «Luna»-палитра, файл `usr/share/color-schemes/QotroLuna.colors`), классическая панель задач внизу на всю ширину без пейджера, иконки `Papirus`, шрифты `Noto Sans` / `JetBrains Mono`, эффекты KWin, кастомный Konsole, Firefox ESR.
- **Брендинг:** иконка из `Icon.png` на кнопке «Пуск» и в *About This System*; логотип в `fastfetch` — блочная Q из `Icon.png` (`usr/share/qotro/logo.txt`); обои — фото тропического пляжа (`usr/share/backgrounds/qotro/qotro-wallpaper.png`, экран входа SDDM тоже), фон загрузчика `splash.png`.
- **Локаль:** английский по умолчанию (`en_US.UTF-8`), переключение раскладки `us/ru` по `Alt+Shift`.
- **Установка:** графический установщик Calamares с поддержкой дуалбута (`os-prober`), словарь `wamerican` для проверки паролей включён.
- **Железо:** прошивки для AMD Radeon Vega, Realtek 8821CE Wi-Fi/BT, Intel Wi-Fi; драйверы ввода Xorg ставятся явно.
- **CLI-утилита:** `qotro` — `help`, `version`, `info`, `net`, `update`, `install PKG...`.

## Известные ограничения

- **Secure Boot не поддерживается.** Образ не содержит подписанного shim, поэтому на машинах с включённым Secure Boot загрузка не гарантирована. Нужно отключить Secure Boot или дождаться поддержки подписанного загрузчика.
- **Проверено только в QEMU.** Оборудование из списка выше заявлено, но не проверено на реальных ноутбуках.
- **Установщик Calamares** использует брендинг пакета `calamares-settings-debian`. Если Debian изменит его формат, хук `0500-qotro-branding` выведет предупреждение, и установщик останется с логотипом Debian.
- **Внешний вид «как в Windows XP» пока частичный.** Схема цветов и панель уже светлые и синие, но окна по-прежнему оформляет Breeze, а  Полное сходство требует своей темы оформления окон (Aurorae). Обои уже фото с пляжем, но исходник был 739×415 и растянут до 1920×1080 — лучше взять версию в полном разрешении.
- **Эффекты KWin** (Wobbly Windows и др.) могут тормозить в виртуальных машинах без 3D-ускорения.
- **Лицензия не выбрана.** Файл `LICENSE` пока не добавлен — до его появления условия использования кода не определены.

## Структура проекта

```
VERSION                                       версия системы (единый источник правды)
Icon.png                                      исходная иконка системы
auto/config                                   параметры live-build (trixie, zstd, зеркало, таймзона)
config/package-lists/qotro.list.chroot        базовые CLI-пакеты и live-boot
config/package-lists/qotro-desktop.list.chroot KDE Plasma 6, Firefox, Calamares, прошивки
config/includes.chroot/                       файлы, попадающие в корень ОС
  etc/skel/.config/                           конфиги KDE (kdeglobals, kwinrc, kxkbrc, konsolerc)
  etc/sddm.conf.d/                            тема экрана входа SDDM
  etc/default/grub.d/qotro.cfg                настройки GRUB (os-prober, имя q'otroOS)
  etc/xdg/kcm-about-distrorc                  брендинг About This System
  etc/xdg/autostart/qotro-kde-firstboot.desktop  первичная настройка Plasma 6 при первом входе
  usr/local/bin/qotro                         системная CLI-утилита
  usr/local/bin/qotro-kde-firstboot           обои, панель, иконка Q (один раз при первом входе)
  usr/share/applications/install-qotroos.desktop  ярлык Calamares
  usr/share/backgrounds/qotro/                обои рабочего стола и SDDM
  usr/share/qotro/                            логотипы и иконки
config/hooks/normal/0500-qotro-branding.hook.chroot  брендинг os-release, Calamares, кэш иконок
config/bootloaders-overrides/                 настройки Syslinux / GRUB и splash.png
scripts/build.sh                              сборка ISO внутри Linux (используется build.ps1)
scripts/make-assets.ps1                       генерация обоев, splash и иконок из Icon.png
tests/test-qotro.sh                           тесты CLI qotro
build.ps1 / run.ps1                           сборка и запуск QEMU из Windows
.github/workflows/ci.yml                      ShellCheck, тесты и PSScriptAnalyzer
```

## Перегенерация графики

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\make-assets.ps1
```

После этого выполните `build.ps1` (полный режим, если менялись иконки в пакетах).
