#!/bin/bash
# Сборка ISO q'otroOS. Запускается внутри WSL-дистрибутива qotro-builder (из build.ps1).
# Поддерживает FAST=1 (.\build.ps1 -Fast): обновляет только конфиги/темы/скрипты без переустановки пакетов.
set -euo pipefail

SRC="$(pwd)"
WORK="/root/qotro-build"
OUT="${QOTRO_OUT:-/mnt/d/qotroOS/out}"
FAST="${QOTRO_FAST:-0}"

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

echo ">>> [1/4] Сохраняю кэш уже скачанных пакетов и копирую конфиги в $WORK"
mkdir -p "$WORK/cache/packages.chroot"
if [ -d "$WORK/chroot/var/cache/apt/archives" ]; then
	cp -n "$WORK/chroot/var/cache/apt/archives"/*.deb "$WORK/cache/packages.chroot/" 2>/dev/null || true
fi
rm -rf "$WORK/auto" "$WORK/config/hooks" "$WORK/config/includes.chroot" \
	"$WORK/config/package-lists" "$WORK/config/bootloaders" "$WORK/config/includes.binary"
mkdir -p "$WORK/config"
cp -r "$SRC/auto" "$WORK/"
for d in hooks includes.chroot includes.binary package-lists; do
	if [ -d "$SRC/config/$d" ]; then cp -r "$SRC/config/$d" "$WORK/config/"; fi
done

# Загрузчики: берём стандартные шаблоны live-build и накладываем свои правки
mkdir -p "$WORK/config/bootloaders"
for b in isolinux syslinux_common grub-pc; do
	cp -a "/usr/share/live/build/bootloaders/$b" "$WORK/config/bootloaders/"
	if [ -d "$SRC/config/bootloaders-overrides/$b" ]; then
		cp -r "$SRC/config/bootloaders-overrides/$b/." "$WORK/config/bootloaders/$b/"
	fi
done

# Защита от Windows-переводов строк (CRLF) в текстовых файлах
find "$WORK/auto" "$WORK/config" -type f \
	! -name '*.png' ! -name '*.jpg' ! -name '*.svg' ! -name '*.bin' ! -name '*.c32' \
	-exec sed -i 's/\r$//' {} +
chmod +x "$WORK"/auto/* "$WORK"/config/hooks/*/*.hook.* 2>/dev/null || true

cd "$WORK"

if [ "$FAST" = "1" ] && [ -d "$WORK/chroot/etc" ] && [ -f "$WORK/.build/chroot_install-packages" ]; then
	echo ">>> [FAST] Быстрая пересборка (пакеты не трогаем, обновляем только конфиги, стиль и ISO)"
	rsync -a "$WORK/config/includes.chroot/" "$WORK/chroot/"
	if [ -f "$WORK/config/hooks/normal/0500-qotro-branding.hook.chroot" ]; then
		cp -f "$WORK/config/hooks/normal/0500-qotro-branding.hook.chroot" "$WORK/chroot/tmp/qotro-hook.sh"
		chmod +x "$WORK/chroot/tmp/qotro-hook.sh"
		chroot "$WORK/chroot" /tmp/qotro-hook.sh
		rm -f "$WORK/chroot/tmp/qotro-hook.sh"
	fi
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

ISO="$(ls -1t "$WORK"/*.iso | head -n1)"
mkdir -p "$OUT"
TARGET="$OUT/qotroos-amd64.iso"
if ! cp -f "$ISO" "$TARGET" 2>/dev/null; then
	TARGET="$OUT/qotroos-amd64-$(date +%Y%m%d-%H%M%S).iso"
	cp -f "$ISO" "$TARGET"
fi
cp -f "$WORK/build.log" "$OUT/build.log" 2>/dev/null || true
echo ">>> Готово: $TARGET ($(du -h "$ISO" | cut -f1))"
