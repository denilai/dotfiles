#!/usr/bin/env bash
# Тесты scripts/aerospace-double-s.sh: окно двойного нажатия, сброс, мусор в состоянии.
# Раскладку подменяет заглушка, окон AeroSpace тест не трогает.
set -u
cd "$(dirname "$0")/.."
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
export STATE_FILE="$D/last" DOUBLE_MS=500 LAYOUT_CMD="$D/stub"
printf '#!/bin/sh\necho x >> "%s/calls"\n' "$D" > "$D/stub"; chmod +x "$D/stub"
S=scripts/aerospace-double-s.sh
fail=0
calls() { [ -f "$D/calls" ] && wc -l < "$D/calls" | tr -d ' ' || echo 0; }
reset() { rm -f "$D/calls" "$STATE_FILE"; }
check() { # имя, ожидалось, факт
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: ожидалось $2, получено $3"; fail=1; fi; }

# пара нажатий с задержкой: имя, пауза (с), ожидаемо вызовов раскладки
pair() { reset; $S; sleep "$2"; $S; check "$1 (пауза $2 с)" "$3" "$(calls)"; }
pair быстро 0.05 1
pair быстро 0.2 1
pair быстро 0.35 1
pair граница-мимо 0.8 0
pair медленно 1.2 0

reset; $S; check "одно нажатие не запускает раскладку" 0 "$(calls)"

reset; $S; sleep 0.1; $S; sleep 0.1; $S
check "тройное: раскладка один раз, третье = первое" 1 "$(calls)"
sleep 0.1; $S
check "тройное+четвёртое: раскладка второй раз" 2 "$(calls)"

reset; $S; sleep 0.8; $S; sleep 0.1; $S
check "медленно, потом быстро: раскладка один раз" 1 "$(calls)"

reset; echo мусор > "$STATE_FILE"; $S; check "мусор в состоянии = первое нажатие" 0 "$(calls)"
reset; echo 99999999999999 > "$STATE_FILE"; $S
check "время из будущего: не двойное" 0 "$(calls)"

reset; for i in 1 2 3 4 5 6; do $S; sleep 0.7; done
check "серия медленных: раскладки нет" 0 "$(calls)"

check "файл состояния не залипает (после раскладки пуст)" "" "$(reset; $S; $S; cat "$STATE_FILE")"
exit $fail
