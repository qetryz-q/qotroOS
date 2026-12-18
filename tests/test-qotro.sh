#!/bin/bash
# Юнит-тесты CLI `qotro`. Не требуют root и установленной q'otroOS.
# Запуск: bash tests/test-qotro.sh
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
QOTRO="$ROOT/config/includes.chroot/usr/local/bin/qotro"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "0.1" > "$TMP/version"
echo "13.1" > "$TMP/debian_version"
export QOTRO_VERSION_FILE="$TMP/version"
export QOTRO_DEBIAN_VERSION_FILE="$TMP/debian_version"

fails=0
pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; fails=$((fails + 1)); }

check() { # check "описание" команда...
	local desc="$1"; shift
	if "$@"; then pass "$desc"; else fail "$desc"; fi
}

# 1. Синтаксис скрипта
check "синтаксис bash" bash -n "$QOTRO"

# 2. help печатает справку и выходит с 0
out="$(bash "$QOTRO" help 2>&1)"; rc=$?
check "help возвращает 0" [ "$rc" -eq 0 ]
check "help содержит версию" grep -q "0.1" <<<"$out"

# 3. Без аргументов показывается help
out="$(bash "$QOTRO" 2>&1)"; rc=$?
check "без аргументов — справка и код 0" [ "$rc" -eq 0 ] && grep -q "Usage" <<<"$out"

# 4. version читает файл версии и Debian-базу
out="$(bash "$QOTRO" version)"
check "version выводит версию q'otroOS" grep -q "q'otroOS 0.1" <<<"$out"
check "version выводит базу Debian" grep -q "Debian 13.1 base" <<<"$out"

# 5. Неизвестная команда — код 1 и сообщение в stderr
err="$(bash "$QOTRO" bogus 2>&1 >/dev/null)"; rc=$?
check "неизвестная команда — код 1" [ "$rc" -eq 1 ]
check "неизвестная команда — сообщение об ошибке" grep -q "unknown command 'bogus'" <<<"$err"

# 6. install без пакетов — код 2, apt не вызывается
err="$(bash "$QOTRO" install 2>&1 >/dev/null)"; rc=$?
check "install без аргументов — код 2" [ "$rc" -eq 2 ]
check "install без аргументов — подсказка" grep -q "укажите хотя бы один пакет" <<<"$err"

# 7. Файла версии нет — не падаем
out="$(QOTRO_VERSION_FILE="$TMP/missing" bash "$QOTRO" version)"
check "нет файла версии — выводится unknown" grep -q "unknown" <<<"$out"

echo
if [ "$fails" -eq 0 ]; then
	echo "Все тесты пройдены."
else
	echo "Провалено тестов: $fails"
	exit 1
fi
