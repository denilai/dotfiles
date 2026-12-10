#!/usr/bin/env bash
# Положение и размер Dock, которые учтены в раскладке AeroSpace: слева, иконки 35, без автоскрытия
# и без увеличения при наведении.
#
#   scripts/macos-dock.sh apply   # выставить эти настройки и перезапустить Dock
#   scripts/macos-dock.sh         # показать текущие
#
# Dock слева лежит только на главном мониторе и сужает его рабочую область (visibleFrame); на встроенном
# экране (воркспейс S) Dock нет, размеры раскладки S от него не зависят. Если поменять размер или положение,
# окна воркспейсов на затронутом мониторе перестроятся, а мерки (Hyper+;, 8) нужно снять заново.
set -euo pipefail
show() {
    local k
    for k in orientation tilesize autohide magnification largesize; do
        printf '%s = %s\n' "$k" "$(defaults read com.apple.dock "$k" 2>/dev/null || echo 'не задано')"
    done
}
case "${1:-}" in
    apply)
        defaults write com.apple.dock orientation -string left
        defaults write com.apple.dock tilesize -int 35
        defaults write com.apple.dock autohide -bool false
        defaults write com.apple.dock magnification -bool false
        killall Dock
        show ;;
    "") show ;;
    *) echo "использование: $0 [apply]" >&2; exit 2 ;;
esac
