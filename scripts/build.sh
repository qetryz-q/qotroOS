#!/bin/bash
# Сборка ISO q'otroOS. Запускается внутри WSL-дистрибутива (из build.ps1) или на Debian/Ubuntu с root.
#
# Переменные окружения:
#   QOTRO_FAST=1      быстрая пересборка: пакеты не переустанавливаются. Если изменились
#                     auto/, списки пакетов или VERSION, автоматически выполняется полная сборка.
#   QOTRO_OUT         каталог для готового ISO (по умолчанию <репозиторий>/out)
#   QOTRO_MIRROR      зеркало Debian (по умолчанию deb.debian.org, см. auto/config)
#   QOTRO_TIMEZONE    часовой пояс live-сессии (по умолчанию Etc/UTC)
set -euo pipefail

SRC="$(pwd)"
WORK="/root/qotro-build"
OUT="${QOTRO_OUT:-$SRC/out}"
FAST="${QOTRO_FAST:-0}"
STAMP="$WORK/.qotro-config-sha"

if [ "$(id -u)" -ne 0 ]; then
	echo "Нужен root" >&2
	exit 1
fi

if ! command -v lb >/dev/null 2>&1; then
	echo ">>> Ставлю live-build и зависимости"
	export DEBIAN_FRONTEND=noninteractive
	apt-get update
	apt-get install -y live-build debootstrap xorriso squashfs-tools isolinux \
		syslinux-common syslinux-utils grub-pc-bin grub-efi-amd64-bin mtools dosfstools rsync zstd
fi

# Отпечаток всего, что меняет состав системы. Если он изменился, FAST-сборка не годится.
CONFIG_SHA="$(cd "$SRC" && cat auto/* config/package-lists/* VERSION | sha256sum | cut -d' ' -f1)"
if [ "$FAST" = "1" ] && [ "$(cat "$STAMP" 2>/dev/null || true)" != "$CONFIG_SHA" ]; then
	echo ">>> [FAST] Изменились auto/, списки пакетов или VERSION: быстрая сборка невозможна, делаю полную"
	FAST=0
fi

echo ">>> [1/4] Сохраняю кэш уже скачанных пакетов и копирую конфиги в $WORK"
mkdir -p "$WORK/cache/packages.chroot"
if [ -d "$WORK/chroot/var/cache/apt/archives" ]; then
	cp -n "$WORK/chroot/var/cache/apt/archives"/*.deb "$WORK/cache/packages.chroot/" 2>/dev/null || true
fi
rm -rf "$WORK/auto" "$WORK/config/hooks" "$WORK/config/includes.chroot" \
	"$WORK/config/package-lists" "$WORK/config/bootloaders" "$WORK/config/includes.binary"
mkdir -p "$WORK/config"
cp -R "$SRC/auto" "$WORK/"
for d in hooks includes.chroot includes.binary package-lists; do
	if [ -d "$SRC/config/$d" ]; then cp -R "$SRC/config/$d" "$WORK/config/"; fi
done

# Версия системы: одна правда в файле VERSION, хук брендинга читает /etc/qotro-version
mkdir -p "$WORK/config/includes.chroot/etc"
install -m 0644 "$SRC/VERSION" "$WORK/config/includes.chroot/etc/qotro-version"

# Загрузчики: берём стандартные шаблоны live-build и накладываем свои правки
mkdir -p "$WORK/config/bootloaders"
for b in isolinux syslinux_common grub-pc; do
	cp -a "/usr/share/live/build/bootloaders/$b" "$WORK/config/bootloaders/"
	if [ -d "$SRC/config/bootloaders-overrides/$b" ]; then
		cp -R "$SRC/config/bootloaders-overrides/$b/." "$WORK/config/bootloaders/$b/"
	fi
done

# Защита от Windows-переводов строк (CRLF) в текстовых файлах
find "$WORK/auto" "$WORK/config" -type f \
	! -name '*.png' ! -name '*.jpg' ! -name '*.svg' ! -name '*.bin' ! -name '*.c32' \
	-exec sed -i 's/\r$//' {} +
chmod +x "$WORK"/auto/* "$WORK"/config/hooks/*/*.hook.* 2>/dev/null || true
chmod +x "$WORK"/config/includes.chroot/usr/local/bin/* 2>/dev/null || true

cd "$WORK"

if [ "$FAST" = "1" ] && [ -d "$WORK/chroot/etc" ] && [ -f "$WORK/.build/chroot_install-packages" ]; then
	echo ">>> [FAST] Быстрая пересборка (пакеты не трогаем, обновляем конфиги, брендинг и ISO)"
	rsync -a "$WORK/config/includes.chroot/" "$WORK/chroot/"
	cp -f "$WORK/config/hooks/normal/0500-qotro-branding.hook.chroot" "$WORK/chroot/tmp/qotro-hook.sh"
	chmod +x "$WORK/chroot/tmp/qotro-hook.sh"
	chroot "$WORK/chroot" /tmp/qotro-hook.sh
	rm -f "$WORK/chroot/tmp/qotro-hook.sh"
	rm -f "$WORK"/.build/binary* "$WORK"/*.iso
	rm -rf "$WORK/binary"
	lb binary
else
	echo ">>> [2/4] Очистка прошлой сборки (кэш пакетов сохраняется)"
	lb clean
	echo ">>> [3/4] Конфигурация (lb config)"
	lb config
	echo ">>> [4/4] Сборка ISO (lb build)"
	lb build
fi

ISO="$(find "$WORK" -maxdepth 1 -name "*.iso" -printf "%T@ %p\n" | sort -rn | head -n1 | cut -d" " -f2-)"
mkdir -p "$OUT"
TARGET="$OUT/qotroos-amd64.iso"
if ! cp -f "$ISO" "$TARGET" 2>/dev/null; then
	TARGET="$OUT/qotroos-amd64-$(date +%Y%m%d-%H%M%S).iso"
	cp -f "$ISO" "$TARGET"
fi
cp -f "$WORK/build.log" "$OUT/build.log" 2>/dev/null || true
echo "$CONFIG_SHA" > "$STAMP"
echo ">>> Готово: $TARGET ($(du -h "$ISO" | cut -f1))"
