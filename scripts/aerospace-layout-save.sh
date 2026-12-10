#!/usr/bin/env bash
# Снять мерки: запомнить расположение и размеры окон воркспейса в фокусе (Hyper+;, 8).
# Дерево (порядок, вложенность) и размеры лежат в ~/.local/state/aerospace/layouts/<воркспейс>.
# Вернуть: aerospace-layout-apply.sh <воркспейс> (Hyper+;, буква воркспейса).
# Окна запоминаются по id: раскладка живёт, пока окна открыты (после закрытия окна — снять заново).
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AS=/opt/homebrew/bin/aerospace
ws=${1:-$("$AS" list-workspaces --focused)}
out="${XDG_STATE_HOME:-$HOME/.local/state}/aerospace/layouts"
mkdir -p "$out"
notify() { osascript -e "display notification \"$1\" with title \"AeroSpace\"" >/dev/null 2>&1 || true; }
n=$("$AS" list-windows --workspace "$ws" --format '%{window-id}' | wc -l | tr -d ' ')
[ "$n" -gt 0 ] || { notify "воркспейс $ws пуст, снимать нечего"; exit 0; }
{
    "$AS" list-windows --workspace "$ws" --format '%{workspace} %{workspace-root-container-layout}' | head -n1
    "$AS" list-windows --workspace "$ws" --format '%{window-id} %{window-parent-container-layout}'
} > "$out/$ws.tree"
"$DIR/aerospace-geom.py" "$ws" > "$out/$ws.geom"
notify "раскладка воркспейса $ws снята: окон $n"
