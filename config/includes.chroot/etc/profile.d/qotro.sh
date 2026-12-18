# shellcheck shell=bash
# shellcheck disable=SC2317
# q'otroOS: настройки интерактивной оболочки для всех пользователей (файл подключается через source)

case "$-" in
	*i*) ;;
	*) return 0 2>/dev/null || exit 0 ;;
esac

# Цветное приглашение: user@qotro:~$
if [ -n "${BASH_VERSION:-}" ]; then
	if [ "$(id -u)" -eq 0 ]; then
		PS1='\[\e[1;31m\]\u\[\e[0m\]@\[\e[1;36m\]\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]# '
	else
		PS1='\[\e[1;35m\]\u\[\e[0m\]@\[\e[1;36m\]\h\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]$ '
	fi
fi

alias ll='ls -lah --color=auto'
alias ls='ls --color=auto'

# Приветствие только один раз за сессию входа и только для обычных пользователей
if [ -z "${QOTRO_GREETED:-}" ] && [ "$(id -u)" -ne 0 ] && command -v fastfetch >/dev/null 2>&1; then
	export QOTRO_GREETED=1
	fastfetch 2>/dev/null
	echo "  Welcome to q'otroOS! Type 'qotro help' to see available commands."
	echo
fi
