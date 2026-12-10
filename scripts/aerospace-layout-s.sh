#!/usr/bin/env bash
# Раскладка воркспейса S: Mail сверху слева, Slack под ним, Calendar справа на всю высоту.
#
#   ┌───────────────┬──────┐
#   │ Mail          │      │
#   ├───────────────┤ Cal  │
#   │ Slack         │      │
#   └───────────────┴──────┘
#
#   scripts/aerospace-layout-s.sh
#
# Идемпотентно: каждый запуск собирает дерево воркспейса заново. Окна берутся по app-id
# (ниже), лишние окна воркспейса остаются в корневом контейнере правее Calendar.
set -euo pipefail

AS="$(command -v aerospace || true)"
[ -x /opt/homebrew/bin/aerospace ] && AS=/opt/homebrew/bin/aerospace
[ -n "$AS" ] || { echo "aerospace не найден" >&2; exit 1; }

WS=S
MAIL_ID='com.google.Chrome.app.fmgjjmmmlfnkbppncabfkddbjimcfncm'      # Gmail
SLACK_ID='com.tinyspeck.slackmacgap'
CAL_ID='com.google.Chrome.app.kjbdgfilnfhdoflbpgamdcdgpehopbep'
# Размеры сняты с руками выставленной раскладки на встроенном экране 1710x1000 после уменьшения Dock
# (10.12.2026 13:45 +04): Calendar 518 px шириной (минимум окна Chrome-приложения 500 px), Mail
# 384 px высотой (это минимум окна Mail), Slack получает остаток колонки (590 px; Calendar 982 px
# высотой). В процентах размеры давали наезд Mail на Slack: они не учитывали отступы и упирались в минимум окна.
CAL_W=${CAL_W:-518}
MAIL_H=${MAIL_H:-384}
GAP=${GAP:-8}                  # gaps.inner/outer из .aerospace.toml

LOG="$HOME/Library/Logs/aerospace-layout-s.log"
mkdir -p "$(dirname "$LOG")"
exec > >(while IFS= read -r l; do printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S %Z')" "$l"; done >> "$LOG") 2>&1
trap 'rc=$?; [ $rc -eq 0 ] || { echo "ОШИБКА: код $rc, строка $LINENO"; osascript -e "display notification \"раскладка S не собрана, см. $LOG\" with title \"AeroSpace\"" >/dev/null 2>&1; }' EXIT
echo "запуск"

win() { "$AS" list-windows --workspace "$WS" --app-bundle-id "$1" --format '%{window-id}' | head -n1; }

# Нет окна — открываем приложение и ждём его окно (до 20 с). Окно Gmail/Calendar AeroSpace
# сам уносит на S (on-window-detected); если оно оказалось на другом воркспейсе, переносим.
ensure() {
  local id=$1 w i
  w=$(win "$id")
  [ -z "$w" ] || { echo "окно есть: $id ($w)"; return 0; }
  echo "окна нет, открываю: $id"
  open -b "$id" || { echo "не удалось открыть $id"; return 1; }
  for i in $(seq 1 100); do
    w=$(win "$id")
    if [ -z "$w" ]; then
      w=$("$AS" list-windows --monitor all --app-bundle-id "$id" --format '%{window-id}' | head -n1)
      [ -z "$w" ] || "$AS" move-node-to-workspace --window-id "$w" "$WS"
      w=$(win "$id")
    fi
    [ -z "$w" ] || { echo "окно появилось: $id ($w)"; return 0; }
    sleep 0.2
  done
  echo "окно не появилось за 20 с: $id"; return 1
}
for id in "$MAIL_ID" "$SLACK_ID" "$CAL_ID"; do ensure "$id"; done
mail=$(win "$MAIL_ID"); slack=$(win "$SLACK_ID"); cal=$(win "$CAL_ID")
# плавающее окно в плитке не участвует (join-with его не видит) — возвращаем в плитку
for w in "$mail" "$slack" "$cal"; do "$AS" layout --window-id "$w" tiling || true; done

# 1. всё в один ряд: root = h_tiles [окна...]
"$AS" flatten-workspace-tree --workspace "$WS"
# 2. порядок: move на краю ряда создаёт вложенные контейнеры, поэтому окна уносим на
#    временный воркспейс и возвращаем по одному — каждое встаёт в конец ряда
TMP=3
[ -z "$("$AS" list-windows --workspace "$TMP" --format '%{window-id}')" ] || TMP=2
for w in "$mail" "$slack" "$cal"; do "$AS" move-node-to-workspace --window-id "$w" "$TMP"; done
for w in "$mail" "$slack" "$cal"; do "$AS" move-node-to-workspace --window-id "$w" "$WS"; done
"$AS" flatten-workspace-tree --workspace "$WS"
# корень — горизонтальный ряд (после открытия новых окон он мог стать вертикальным)
"$AS" layout --window-id "$mail" h_tiles || true
# 3. Mail + Slack — в вертикальную колонку
"$AS" focus --window-id "$mail"
"$AS" join-with right
# 4. размеры: сначала поровну, затем сдвиг на нужную дельту
"$AS" balance-sizes --workspace "$WS"
# размер экрана, на котором лежит воркспейс (не главного): индекс NSScreen из AeroSpace
scr=$("$AS" list-windows --workspace "$WS" --app-bundle-id "$MAIL_ID" --format '%{monitor-appkit-nsscreen-screens-id}')
read -r W H < <(osascript -l JavaScript -e "ObjC.import('Cocoa'); var f=\$.NSScreen.screens.objectAtIndex($scr-1).visibleFrame; Math.round(f.size.width)+' '+Math.round(f.size.height)")
# после balance-sizes ряд делится пополам: Calendar = (W - 3*GAP) / 2, Mail = (H - 3*GAP) / 2
"$AS" resize --window-id "$cal"  width  "$(( CAL_W - (W - 3 * GAP) / 2 ))"
"$AS" resize --window-id "$mail" height "$(( MAIL_H - (H - 3 * GAP) / 2 ))"
"$AS" focus --window-id "$slack"
