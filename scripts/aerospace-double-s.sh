#!/usr/bin/env bash
# Двойное Hyper+S: второе нажатие в пределах DOUBLE_MS мс после первого запускает раскладку S.
# Вызывается из ~/.aerospace.toml после 'workspace S'. Режимов AeroSpace не использует,
# поэтому другие Hyper-привязки между нажатиями работают как обычно и залипать нечему.
#
#   scripts/aerospace-double-s.sh
#
# Переопределения (для тестов): DOUBLE_MS, STATE_FILE, LAYOUT_CMD.
set -u
DOUBLE_MS=${DOUBLE_MS:-500}
STATE_FILE=${STATE_FILE:-${TMPDIR:-/tmp}/aerospace-double-s.last}
LAYOUT_CMD=${LAYOUT_CMD:-$HOME/repos/personal/dotfiles/scripts/aerospace-layout-s.sh}

now=$(perl -MTime::HiRes=time -e 'printf "%d", time*1000')
last=$(cat "$STATE_FILE" 2>/dev/null || echo 0)
case $last in ''|*[!0-9]*) last=0 ;; esac

if [ "$last" -gt 0 ] && [ "$now" -ge "$last" ] && [ $(( now - last )) -le "$DOUBLE_MS" ]; then
  : > "$STATE_FILE"        # сброс: третье нажатие снова считается первым
  exec "$LAYOUT_CMD"
fi
echo "$now" > "$STATE_FILE"
