#!/usr/bin/env bash
# Безопасное переключение нативного fullscreen macOS для окна в фокусе.
#
#   scripts/aerospace-native-fullscreen.sh [window-id]
#
# Обычный toggle (`macos-native-fullscreen`) на «залипшем» окне (AeroSpace считает его
# macos_native_fullscreen, хотя приложение уже не в fullscreen) включает fullscreen ещё раз,
# и окно уезжает на скрытые координаты. Поэтому направление выбирается по состоянию окна:
#   - окно в macos_native_fullscreen → `off`; если после этого оно всё ещё числится в
#     fullscreen, оно залипло, и его расклеивает scripts/aerospace-unstick.sh;
#   - иначе → `on`.
# AeroSpace после выхода из fullscreen ставит окно в тайлы, даже если оно было плавающим:
# раскладка запоминается перед `on` (в ${XDG_STATE_HOME:-~/.local/state}/aerospace/) и
# возвращается после `off`.
# Дерево воркспейса AeroSpace при выходе из fullscreen тоже теряет: окно возвращается в корень,
# вложенные контейнеры (например, вертикальная колонка в горизонтальном ряду) расплющиваются.
# Поэтому перед `on` запоминается порядок окон воркспейса и layout их родительских контейнеров,
# после `off` дерево собирается заново: плоский ряд, порядок как был, подряд идущие окна во
# вложенном контейнере снова склеиваются через join-with. Размеры окон запоминаются через
# Accessibility (aerospace-geom.py) и подгоняются resize после сборки. Если набор окон воркспейса за это время изменился, дерево не трогается.
# Воркспейс S после выхода собирается заново aerospace-layout-s.sh, а не по снимку.
# Запускается из сервисного режима AeroSpace (Hyper+;, затем N).
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# AeroSpace запускает скрипт с урезанным PATH
AS="$(command -v aerospace || true)"
[ -x /opt/homebrew/bin/aerospace ] && AS=/opt/homebrew/bin/aerospace
[ -n "$AS" ] || { echo "aerospace не найден" >&2; exit 1; }

id="${1:-$("$AS" list-windows --focused --format '%{window-id}')}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/aerospace"
saved="$state/native-fullscreen-$id"
restore() {
    if [ "$(cat "$saved" 2>/dev/null)" = floating ]; then
        "$AS" layout --window-id "$id" floating || true
    fi
    rm -f "$saved"
}
tree_saved="$state/native-fullscreen-tree-$id"
geom_saved="$state/native-fullscreen-geom-$id"

# снимок дерева: строка 1 — воркспейс и layout корня, далее «id layout-родителя» в порядке обхода
snapshot_tree() {
    local ws
    ws=$("$AS" list-windows --all --format '%{window-id} %{workspace}' | awk -v id="$id" '$1==id {print $2}')
    [ -n "$ws" ] || return 0
    {
        "$AS" list-windows --workspace "$ws" --format '%{workspace} %{workspace-root-container-layout}' | head -n1
        "$AS" list-windows --workspace "$ws" --format '%{window-id} %{window-parent-container-layout}'
    } > "$tree_saved" || rm -f "$tree_saved"
    "$DIR/aerospace-geom.py" "$ws" > "$geom_saved" 2>/dev/null || rm -f "$geom_saved"
}

# вернуть запомненные размеры окон (aerospace-geom.py читает их через Accessibility)
restore_sizes() {
    local ws=$1
    [ -s "$geom_saved" ] && "$DIR/aerospace-geom.py" "$ws" --apply "$geom_saved" || true
    rm -f "$geom_saved"
}

restore_tree() {
    [ -f "$tree_saved" ] || return 0
    local ws root ids cur tmp w l g first dir=right
    read -r ws root < "$tree_saved"
    # воркспейс S собирает свой скрипт по заданным размерам: Gmail и Calendar — окна Chrome-приложений,
    # Accessibility отдаёт для них одинаковый размер, снимок размеров врёт и дерево собралось бы неверно
    if [ "$ws" = S ] && [ -x "$DIR/aerospace-layout-s.sh" ]; then
        rm -f "$tree_saved" "$geom_saved"
        "$DIR/aerospace-layout-s.sh" || true
        echo "воркспейс S собран заново скриптом раскладки"
        return 0
    fi
    ids=$(tail -n +2 "$tree_saved" | awk '{print $1}')
    # без вложенности восстанавливать нечего
    tail -n +2 "$tree_saved" | awk -v r="$root" '$2!=r {n++} END {exit n?0:1}' || { restore_sizes "$ws"; rm -f "$tree_saved"; return 0; }
    cur=$("$AS" list-windows --workspace "$ws" --format '%{window-id}' | sort)
    if [ "$cur" != "$(printf '%s\n' $ids | sort)" ]; then
        echo "набор окон воркспейса $ws изменился, дерево не восстанавливаю"; rm -f "$tree_saved" "$geom_saved"; return 0
    fi
    # дерево собирает aerospace-geom.py по позициям окон, затем возвращает размеры
    "$DIR/aerospace-geom.py" "$ws" --apply "$geom_saved" --tree "$tree_saved" || true
    rm -f "$geom_saved"
    rm -f "$tree_saved"
    echo "дерево воркспейса $ws восстановлено"
}
layout() { "$AS" list-windows --monitor all --format '%{window-id} %{window-layout}' | awk -v id="$id" '$1==id {print $2}'; }

if [ "$(layout)" = macos_native_fullscreen ]; then
    "$AS" macos-native-fullscreen --window-id "$id" off || true
    # выход из fullscreen — анимация macOS, ждём до 3 с
    for _ in $(seq 1 15); do
        [ "$(layout)" = macos_native_fullscreen ] || { restore; restore_tree; echo "окно $id: fullscreen выключен"; exit 0; }
        sleep 0.2
    done
    echo "окно $id залипло, расклеиваю"
    "$DIR/aerospace-unstick.sh" "$id"
    restore; restore_tree
else
    mkdir -p "$state"
    snapshot_tree
    case "$(layout)" in floating) echo floating ;; *) echo tiling ;; esac > "$saved"
    "$AS" macos-native-fullscreen --window-id "$id" on
    echo "окно $id: fullscreen включён"
fi
