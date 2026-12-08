#!/bin/sh
# Tests without Plasma: syntax, dry-run, snapshots, live restore (fake dbus-send).
set -eu
cd "$(dirname "$0")"
KLS="$PWD/kde-layout-switch"
fail() { echo "FAIL: $*" >&2; exit 1; }

sh -n kde-layout-switch install.sh test.sh
python3 -I -c 'import json,sys; json.load(open(sys.argv[1]))' plasmoid/metadata.json 2>/dev/null || ! command -v python3 >/dev/null || fail 'metadata.json'
for l in $("$KLS" --list | cut -d' ' -f1); do
  out="$("$KLS" --dry-run "$l")" || fail "dry-run $l"
  case "$out" in *"try {"*"catch (e)"*) ;; *) fail "$l: no try/catch" ;; esac
  ! command -v node >/dev/null || printf '%s' "$out" | node --check - || fail "$l: JS syntax"
done
# Side dock: full-width top panel first (KWin gives it the corner), dock with the launcher below
out="$("$KLS" --dry-run left-dock)"
case "$out" in *"topbar(false, true);"*"dashboard(l)"*) ;; *) fail "side dock layout" ;; esac
case "$out" in *'top.opacity = "opaque"; l.opacity = "opaque";'*) ;; *) fail "side dock panels not opaque (Ubuntu 26.04)" ;; esac
case "$out" in *"top.offset"*|*'"custom"; top'*) fail "side dock must not offset the top panel by hand" ;; esac
out="$("$KLS" --dry-run modern-dock)"
case "$out" in *"topbar(true, false);"*"tasks(dock, false, APPS, true); trash(dock);"*) ;; *) fail "modern: top bar / dock" ;; esac
case "$out" in *"dashboard(dock"*) fail "modern: the dock must not have a launcher (top bar only)" ;; esac
# Modern and Side dock: clock + bell centered between two spacers, bell out of the tray;
# Compact keeps its own panel
for l in modern-dock left-dock; do
  case "$("$KLS" --dry-run "$l")" in *"spacer(t); clock(t, true); bell(t); spacer(t); tray(t, true); session(t)"*) ;; *) fail "$l top bar" ;; esac
done
case "$("$KLS" --dry-run top-compact)" in *"launcher(t); tasks(t, true, []); sep(t);"*) ;; *) fail "compact panel" ;; esac
# launchers use the distribution's logo (start-here), like Fedora's own settings
case "$("$KLS" --dry-run classic)" in *'icon: "start-here"'*) ;; *) fail "launcher icon" ;; esac
out="$("$KLS" --dry-run classic)"
case "$out" in *"show_requestLogoutScreen: true"*) ;; *) fail "logout screen button" ;; esac
case "$out" in *"length: GAP"*) ;; *) fail "gaps between widgets" ;; esac
"$KLS" --dry-run modern-dock | grep -q userswitcher && fail "user switcher still used"
# layouts never touch theme, icons, wallpaper or locale (only panels and their widgets)
for l in $("$KLS" --list | cut -d' ' -f1); do
  # code only: comments are stripped first
  if "$KLS" --dry-run "$l" | tr '\n' '\001' | sed 's,/\*[^*]*\*\+\([^/*][^*]*\*\+\)*/,,g' | tr '\001' '\n' | grep -Eq '\btheme\b|wallpaper|ConfigFile\(|\blocale\b|iconTheme'; then fail "$l touches global appearance"; fi
done
# docks: no margins separator before the trash (it would shrink the trash icon)
for l in modern-dock left-dock; do
  case "$("$KLS" --dry-run "$l")" in *"sep(dock)"*|*"sep(l)"*) fail "$l: separator in dock" ;; esac
done
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
if "$KLS" --dry-run bogus >"$T/out" 2>&1; then fail "bogus accepted"; fi
[ "$(grep -c 'created' "$T/out" || true)" = 0 ] || fail "bogus printed a script"

mkdir -p "$T/bin" "$T/home/.config"
# fake dbus-send: Plasma is running; dumpCurrentLayoutJS prints $T/state as hex like the real
# dbus-send (print_hex in dbus-print-message.c); evaluateScript is logged, fails if $T/fail exists
cat > "$T/bin/dbus-send" <<FAKE
#!/bin/sh
echo "\$*" >> "$T/dbus.log"
case "\$*" in
  *NameHasOwner*) echo "method return"; echo "   boolean true" ;;
  *dumpCurrentLayoutJS*) echo "method return"; echo "   array of bytes ["
    od -An -v -tx1 "$T/state" | sed 's/^/      /'; echo "   ]" ;;
  *evaluateScript*) [ ! -f "$T/fail" ] || { echo "Error org.freedesktop.DBus.Error.Failed: boom" >&2; exit 1; }
    printf '%s' "\$*" > "$T/script"; echo "method return" ;;
esac
FAKE
chmod +x "$T/bin/dbus-send"
export PATH="$T/bin:$PATH" HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" XDG_DATA_HOME="$T/home/data"
B="$T/home/data/kde-layout-switch"
A="$XDG_CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
state() { printf 'var plasma = getApiVersion(1);\n\nvar layout = {"panels": [{"name": "%s é"}]};\n\nplasma.loadSerializedLayout(layout);\n' "$1" > "$T/state"; }

# first apply: your own panels saved once (byte for byte, UTF-8 too), plus an undo snapshot
state mine; "$KLS" classic >/dev/null || fail "apply"
cmp -s "$T/state" "$B/original.js" || fail "original.js is not Plasma's dump"
grep -q 'org.kde.plasma.icontasks' "$T/script" || fail "layout script not sent"
state tool1; "$KLS" modern-dock >/dev/null
cmp -s "$T/state" "$B/original.js" && fail "original.js overwritten"
for i in 1 2 3 4 5 6; do state "x$i"; "$KLS" classic >/dev/null; done
[ "$(ls "$B"/layout.*.js | wc -l)" = 5 ] || fail "pruning"

# restore original: live, from the dump, desktops left alone
state current
"$KLS" --restore original >/dev/null || fail "restore original"
grep -q '"name": "mine é"' "$T/script" || fail "restore did not send original.js"
grep -q 'layout.desktops = \[\]' "$T/script" || fail "desktops not left out"
[ "$(grep -c 'loadSerializedLayout' "$T/script")" = 1 ] || fail "dump's own load line not replaced"
# undo: --restore brings back the newest snapshot (the state before the restore)
"$KLS" --restore >/dev/null || fail "restore latest"
grep -q '"name": "current é"' "$T/script" || fail "restore latest picked the wrong snapshot"

# a script error: apply fails, shows Plasma's reason without the D-Bus noise, and keeps
# no undo snapshot (it would equal the current panels, so --restore would do nothing)
touch "$T/fail"; newest="$(ls -1t "$B"/layout.*.js | head -n 1)"
if "$KLS" classic >"$T/out" 2>&1; then fail "script error ignored"; fi
[ "$(ls -1t "$B"/layout.*.js | head -n 1)" = "$newest" ] || fail "failed apply left an undo snapshot"
[ "$(ls "$B"/layout.*.js | wc -l)" = 5 ] || fail "failed apply pruned an old undo snapshot"
grep -q boom "$T/out" || fail "Plasma error text not shown"
grep -q "DBus.Error" "$T/out" && fail "D-Bus noise in error message"
rm -f "$T/fail"

# Plasma not answering the dump: nothing is applied
mv "$T/state" "$T/state.off"; : > "$T/state"; : > "$T/dbus.log"
if "$KLS" classic >/dev/null 2>&1; then fail "applied without a backup"; fi
grep -q evaluateScript "$T/dbus.log" && fail "layout sent without a backup"
mv "$T/state.off" "$T/state"

# --current: the layout applied last, cleared by a restore
state now
"$KLS" left-dock >/dev/null; [ "$("$KLS" --current)" = left-dock ] || fail "--current after apply"
"$KLS" --restore >/dev/null; [ -z "$("$KLS" --current)" ] || fail "--current not cleared by restore"

# --wallpaper: the image of the desktop's org.kde.image wallpaper (a package gives its first image)
mkdir -p "$T/wp/contents/images"; : > "$T/wp/contents/images/1920x1080.png"
printf '[Containments][1][General]\nImage=nope\n\n[Containments][2][Wallpaper][org.kde.image][General]\nImage=file://%s/wp/\n' "$T" > "$A"
[ "$("$KLS" --wallpaper)" = "$T/wp/contents/images/1920x1080.png" ] || fail "--wallpaper"
: > "$A"; [ -z "$("$KLS" --wallpaper)" ] || fail "--wallpaper should print nothing when unknown"

# unknown name is reported as such, even before checking Plasma
"$KLS" clasic 2>&1 | grep -q "unknown layout" || fail "unknown name message"
# a typo after --restore is refused, never a silent undo
if "$KLS" --restore orignal >/dev/null 2>&1; then fail "--restore typo accepted"; fi

# a snapshot too big for one D-Bus argument (128 KiB) is kept, with a warning on stderr
{ cat "$T/state"; head -c 130000 /dev/zero | tr '\0' a; } > "$T/big"; mv "$T/big" "$T/state"; rm -f "$B/original.js"
"$KLS" --save-original 2>"$T/err" >/dev/null || fail "big save-original"
grep -q 'warning:' "$T/err" || fail "no warning for a too big snapshot"
[ -f "$B/original.js" ] && [ -z "$(ls "$B"/*.tmp 2>/dev/null)" ] || fail "big snapshot not saved cleanly"

# --save-original keeps the first state and never overwrites it
rm -rf "$B"; state first
"$KLS" --save-original >/dev/null || fail "save-original"
state later; "$KLS" --save-original
grep -q '"first é"' "$B/original.js" || fail "original.js overwritten"

# no arguments: opens the Plasma widget in plasmawindowed (after install)
printf '#!/bin/sh\necho "$*" > "%s/pw.log"\n' "$T" > "$T/bin/plasmawindowed"; chmod +x "$T/bin/plasmawindowed"
if "$KLS" >/dev/null 2>&1; then fail "window opened before install"; fi
mkdir -p "$XDG_DATA_HOME/plasma/plasmoids/io.github.kdelayoutswitch"
"$KLS" || fail "window"
grep -qx io.github.kdelayoutswitch "$T/pw.log" || fail "plasmawindowed not started with the widget"

# the widget id, the commands it runs and the layout list must match the script
Q=plasmoid/contents/ui/main.qml
grep -q '"Id": "io.github.kdelayoutswitch"' plasmoid/metadata.json || fail "widget id"
"$KLS" --list | while read -r l d; do grep -q "id: \"$l\".*blurb: \"$d\"" "$Q" || fail "window text for $l differs from --list"; done
grep -q -- '--restore original' "$Q" && grep -q -- '--save-original' "$Q" || fail "window commands"

# install / uninstall leave nothing behind (also the old link handler)
H="$T/ihome"; mkdir -p "$H/.local/share/applications"; : > "$H/.local/share/applications/kde-layout-switch-url.desktop"
HOME="$H" XDG_DATA_HOME="$H/.local/share" sh install.sh >/dev/null || fail "install"
[ -f "$H/.local/share/plasma/plasmoids/io.github.kdelayoutswitch/contents/ui/main.qml" ] || fail "widget not installed"
[ ! -e "$H/.local/share/applications/kde-layout-switch-url.desktop" ] || fail "old link handler left"
HOME="$H" XDG_DATA_HOME="$H/.local/share" sh install.sh --uninstall >/dev/null
[ -z "$(find "$H" -type f)" ] || fail "uninstall left files: $(find "$H" -type f)"

echo "all tests passed"
