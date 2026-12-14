#!/bin/sh
set -eu

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
BIN_DIR="${HOME}/.local/bin"   # the window (plasmoid/main.qml) calls the script here
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
APPS_DIR="$DATA_HOME/applications"
ICON_DIR="$DATA_HOME/icons/hicolor/scalable/apps"
DATA_DIR="$DATA_HOME/kde-layout-switch"
APPLET_DIR="$DATA_HOME/plasma/plasmoids/io.github.kdelayoutswitch"

# also removes what older versions installed (link handler), so nothing piles up
remove_files() {
  rm -f "$BIN_DIR/kde-layout-switch" "$APPS_DIR/kde-layout-switch.desktop" \
    "$APPS_DIR/kde-layout-switch-url.desktop" "$ICON_DIR/kde-layout-switch.svg"
  rm -rf "$APPLET_DIR"
}

if [ "${1:-}" = "--uninstall" ] || [ "${1:-}" = "--purge" ]; then
  remove_files
  if [ "$1" = "--purge" ]; then
    rm -rf "$DATA_DIR"
    echo "Uninstalled KDE Layout Switch and deleted its backups."
  else
    echo "Uninstalled KDE Layout Switch (backups kept in $DATA_DIR; use --purge to delete them)."
  fi
  exit 0
fi

remove_files
mkdir -p "$BIN_DIR" "$APPS_DIR" "$ICON_DIR" "$APPLET_DIR"
install -m 755 "$SRC_DIR/kde-layout-switch" "$BIN_DIR/kde-layout-switch"
install -m 644 "$SRC_DIR/assets/kde-layout-switch.svg" "$ICON_DIR/kde-layout-switch.svg"
cp -R "$SRC_DIR/plasmoid/." "$APPLET_DIR/"

cat > "$APPS_DIR/kde-layout-switch.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Panel Layout
Comment=Try native KDE Plasma panel layouts and go back to your own
Comment[pt]=Experimente layouts de painel nativos do KDE Plasma e volte aos seus
Comment[es]=Prueba diseños de panel nativos de KDE Plasma y vuelve a los tuyos
Comment[de]=Native KDE-Plasma-Leistenlayouts ausprobieren und zu Ihren eigenen zurückkehren
Comment[fr]=Essayez les dispositions de panneaux natives de KDE Plasma et revenez aux vôtres
Exec="$BIN_DIR/kde-layout-switch"
Icon=kde-layout-switch
Terminal=false
Categories=Settings;DesktopSettings;Qt;KDE;
Keywords=plasma;kde;layout;dock;panel;
DESKTOP

echo "Installed. Open \"Panel Layout\" from the app menu, or run: kde-layout-switch"
case ":$PATH:" in *":$BIN_DIR:"*) ;; *) echo "Note: add $BIN_DIR to your PATH for the command line." ;; esac
