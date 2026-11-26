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
CAL_W_PCT=${CAL_W_PCT:-31}    # ширина Calendar, % экрана (минимум окна Chrome-приложения 500 px)
MAIL_H_PCT=${MAIL_H_PCT:-36}   # высота Mail, % высоты колонки (минимум окна Mail около 375 px)

win() { "$AS" list-windows --workspace "$WS" --app-bundle-id "$1" --format '%{window-id}' | head -n1; }
mail=$(win "$MAIL_ID"); slack=$(win "$SLACK_ID"); cal=$(win "$CAL_ID")
for v in mail slack cal; do
  [ -n "${!v}" ] || { echo "на воркспейсе $WS нет окна: $v" >&2; exit 1; }
done

# 1. всё в один ряд: root = h_tiles [окна...]
"$AS" flatten-workspace-tree --workspace "$WS"
# 2. порядок: move на краю ряда создаёт вложенные контейнеры, поэтому окна уносим на
#    временный воркспейс и возвращаем по одному — каждое встаёт в конец ряда
TMP=3
[ -z "$("$AS" list-windows --workspace "$TMP" --format '%{window-id}')" ] || TMP=2
for w in "$mail" "$slack" "$cal"; do "$AS" move-node-to-workspace --window-id "$w" "$TMP"; done
for w in "$mail" "$slack" "$cal"; do "$AS" move-node-to-workspace --window-id "$w" "$WS"; done
"$AS" flatten-workspace-tree --workspace "$WS"
# 3. Mail + Slack — в вертикальную колонку
"$AS" focus --window-id "$mail"
"$AS" join-with right
# 4. размеры: сначала поровну, затем сдвиг на нужную дельту
"$AS" balance-sizes --workspace "$WS"
# размер экрана, на котором лежит воркспейс (не главного): индекс NSScreen из AeroSpace
scr=$("$AS" list-windows --workspace "$WS" --app-bundle-id "$MAIL_ID" --format '%{monitor-appkit-nsscreen-screens-id}')
read -r W H < <(osascript -l JavaScript -e "ObjC.import('Cocoa'); var f=\$.NSScreen.screens.objectAtIndex($scr-1).visibleFrame; Math.round(f.size.width)+' '+Math.round(f.size.height)")
"$AS" resize --window-id "$cal"  width  "-$(( W / 2 - W * CAL_W_PCT / 100 ))"
"$AS" resize --window-id "$mail" height "-$(( H / 2 * (50 - MAIL_H_PCT) / 50 ))"
"$AS" focus --window-id "$slack"
