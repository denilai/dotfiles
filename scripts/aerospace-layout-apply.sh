#!/usr/bin/env bash
# Расставить окна воркспейса так, как их снял aerospace-layout-save.sh (Hyper+;, буква воркспейса).
# Воркспейс S собирает aerospace-layout-s.sh (размеры Chrome-приложений Gmail и Calendar через
# Accessibility снять нельзя).
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AS=/opt/homebrew/bin/aerospace
ws=$1
notify() { osascript -e "display notification \"$1\" with title \"AeroSpace\"" >/dev/null 2>&1 || true; }
if [ "$ws" = S ]; then exec "$DIR/aerospace-layout-s.sh"; fi
dir="${XDG_STATE_HOME:-$HOME/.local/state}/aerospace/layouts"
[ -s "$dir/$ws.tree" ] && [ -s "$dir/$ws.geom" ] || { notify "для воркспейса $ws нет снятой раскладки (Hyper+;, 8)"; exit 0; }
cur=$("$AS" list-windows --workspace "$ws" --format '%{window-id}' | sort)
want=$(tail -n +2 "$dir/$ws.tree" | awk '{print $1}' | sort)
[ "$cur" = "$want" ] || { notify "окна воркспейса $ws изменились, сними раскладку заново (Hyper+;, 8)"; exit 0; }
"$AS" workspace "$ws" >/dev/null 2>&1 || true
"$DIR/aerospace-geom.py" "$ws" --apply "$dir/$ws.geom" --tree "$dir/$ws.tree"
notify "раскладка воркспейса $ws восстановлена"
