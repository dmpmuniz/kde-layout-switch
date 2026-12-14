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
case "$("$KLS" --dry-run classic)" in *'var LAUNCHER_ICON = LOGO ? { icon: LOGO } : {};'*) ;; *) fail "launcher icon" ;; esac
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
# launcher icon: the logo this system has (start-here, else emblem-<os-release ID>), else none:
# never a name with no icon behind it (Debian has no start-here: a broken icon)
logo() { XDG_DATA_DIRS="$T/no-icons" "$KLS" --dry-run classic | sed -n 's/^var LOGO = "\(.*\)";$/\1/p'; }
[ -z "$(logo)" ] || fail "launcher logo set with no icon installed: $(logo)"
os_id="$(sed -n 's/^ID=//p' /etc/os-release 2>/dev/null | tr -d "\"'")"
mkdir -p "$XDG_DATA_HOME/icons/hicolor/scalable/emblems" "$XDG_DATA_HOME/icons/hicolor/scalable/places"
: > "$XDG_DATA_HOME/icons/hicolor/scalable/emblems/emblem-$os_id.svg"
[ -z "$os_id" ] || [ "$(logo)" = "emblem-$os_id" ] || fail "launcher logo: emblem-$os_id not used: '$(logo)'"
# icons named after the distribution: the ID as a whole word, the real logo first, no white variant
if [ -n "$os_id" ]; then
  : > "$XDG_DATA_HOME/icons/hicolor/scalable/emblems/emblem-$os_id-white.svg"
  : > "$XDG_DATA_HOME/icons/hicolor/scalable/emblems/x${os_id}y.svg"
  [ "$(logo)" = "emblem-$os_id" ] || fail "launcher logo: picked '$(logo)' over emblem-$os_id"
  : > "$XDG_DATA_HOME/icons/hicolor/scalable/places/$os_id-logo.svg"
  [ "$(logo)" = "$os_id-logo" ] || fail "launcher logo: $os_id-logo not first: '$(logo)'"
fi
: > "$XDG_DATA_HOME/icons/hicolor/scalable/places/start-here.svg"
[ "$(logo)" = start-here ] || fail "launcher logo: start-here not first: '$(logo)'"
rm -rf "$XDG_DATA_HOME/icons"
A="$XDG_CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
state() { printf 'var plasma = getApiVersion(1);\n\nvar layout = {"panels": [{"name": "%s é"}]};\n\nplasma.loadSerializedLayout(layout);\n' "$1" > "$T/state"; }

# first apply: your own panels saved once (byte for byte, UTF-8 too), plus an undo snapshot
state mine; "$KLS" classic >/dev/null || fail "apply"
cmp -s "$T/state" "$B/original.js" || fail "original.js is not Plasma's dump"
[ "$(grep -c dumpCurrentLayoutJS "$T/dbus.log")" = 1 ] || fail "first apply asked Plasma for the same panels twice"
cmp -s "$T/state" "$(ls -1t "$B"/layout.*.js | head -n 1)" || fail "first undo snapshot is not Plasma's dump"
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

# Restore brings back the panels you made last, not the first ones ever saved: with no
# layout of this app on, the next change saves your panels as original.js again
"$KLS" --restore original >/dev/null; state handmade; "$KLS" classic >/dev/null
grep -q '"handmade é"' "$B/original.js" || fail "your newer own panels were not kept for Restore"
# ...but never a layout of this app: not after an undo (--restore)
"$KLS" modern-dock >/dev/null; "$KLS" --restore >/dev/null; state undone; "$KLS" classic >/dev/null
grep -q '"handmade é"' "$B/original.js" || fail "an undo was taken as your own panels"
[ "$("$KLS" --current)" = classic ] || fail "--current after an undo and apply"
# an undo from an older version left no "current": Restore still brings back original.js
rm -f "$B/current"; state oldundo; "$KLS" --restore original >/dev/null
grep -q '"name": "handmade é"' "$T/script" || fail "Restore took the panels on screen as your own"

# --wallpaper: the image of the desktop's org.kde.image wallpaper (a package: its 1920x1080 image)
mkdir -p "$T/wp/contents/images"; : > "$T/wp/contents/images/1920x1080.png"; : > "$T/wp/contents/images/1024x768.png"
printf '[Containments][1][General]\nImage=nope\n\n[Containments][2][Wallpaper][org.kde.image][General]\nImage=file://%s/wp/\n' "$T" > "$A"
[ "$("$KLS" --wallpaper)" = "$T/wp/contents/images/1920x1080.png" ] || fail "--wallpaper"
: > "$A"; [ -z "$("$KLS" --wallpaper)" ] || fail "--wallpaper should print nothing when unknown"
rm -f "$A"; "$KLS" --wallpaper >/dev/null || fail "--wallpaper fails without appletsrc"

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

# ---- layout files: Export / Import / imported layouts, run for real in Node against a fake
# plasmashell (panels kept in desk.json; widget.index = place in the panel's AppletOrder) ----
if command -v node >/dev/null; then
cat > "$T/plasma.js" <<'JS'
const fs = require("fs");
const [stateFile, scriptFile] = process.argv.slice(2);
const st = JSON.parse(fs.readFileSync(stateFile, "utf8"));
const printed = [], live = [];
let nextId = st.nextId || 100;
function print(s) { printed.push(String(s)); }
function userDataPath() { return "/home/test"; }
function applicationPath(id) { return st.apps[id] || ""; }
const knownWidgetTypes = st.known, gridUnit = 18, languageId = "en";
const screens = st.screens || [{ width: 1920, height: 1080 }], screenCount = screens.length;
function screenGeometry(n) { return screens[n] || screens[0]; }
function panels() { return live.slice(); }
const plasma = { loadSerializedLayout() {} };
// config groups as "a/b"; "" = the widget's own top level (where the tray keeps SystrayContainmentId)
class W {
  constructor(p, d) { this.p = p; this.type = d.type; this.cfg = d.cfg || {}; this.id = d.id || nextId++; this.currentConfigGroup = []; }
  get grp() { return this.currentConfigGroup.join("/"); }
  get index() { return this.p.order.indexOf(this.id); }
  get configGroups() { return Object.keys(this.cfg).filter(g => g !== ""); }
  get configKeys() { return Object.keys(this.cfg[this.grp] || {}); }
  readConfig(k, d) { const g = this.cfg[this.grp] || {}; return k in g ? g[k] : d; }
  get geometry() { return this.geo || {}; }
  remove() { this.p.ws.splice(this.p.ws.indexOf(this), 1); }
  writeConfig(k, v) { (this.cfg[this.grp] = this.cfg[this.grp] || {})[k] = v; }
}
// the system tray's inner container, made by Plasma together with the tray
const inner = {};
Object.entries(st.inner || {}).forEach(([id, c]) => { inner[id] = new W(null, { id: Number(id), type: "org.kde.plasma.private.systemtray", cfg: c.cfg }); });
function desktopById(id) { return inner[id]; }
function addTo(p, t) {
  const w = new W(p, { type: t });
  if (t === "org.kde.plasma.systemtray") { const c = new W(null, { type: "org.kde.plasma.private.systemtray" }); inner[c.id] = c; w.cfg[""] = { SystrayContainmentId: c.id }; }
  return w;
}
const PROPS = ["screen", "location", "height", "floating", "floatingApplets", "hiding", "lengthMode", "alignment",
  "opacity", "maximumLength", "minimumLength", "offset"];
class Panel {
  constructor(d) {
    d = d || {};
    Object.assign(this, { screen: 0, location: "bottom", height: 44, floating: false, floatingApplets: false, hiding: "none",
      lengthMode: "fill", alignment: "center", opacity: "adaptive", maximumLength: 0, minimumLength: 0, offset: 0 }, d.props || {});
    this.id = d.id || nextId++;
    this.ws = (d.ws || []).map(w => new W(this, w));
    this.order = d.order || this.ws.map(w => w.id);
    live.push(this);
  }
  addWidget(t) { const w = addTo(this, t); this.ws.push(w); this.order.push(w.id); return w; }
  widgets() { return this.ws.slice(); }
  remove() { live.splice(live.indexOf(this), 1); }
}
(st.panels || []).forEach(d => new Panel(d));
class Desk {
  constructor(d) { this.id = d.id; this.ws = []; this.ws = (d.ws || []).map(w => Object.assign(new W(this, w), { geo: w.geo })); this.order = []; }
  widgets() { return this.ws.slice(); }
  addWidget(t, x, y, w, h) { const n = new W(this, { type: t }); n.geo = { x, y, width: w, height: h }; this.ws.push(n); return n; }
  widgetById(id) { return this.ws.find(w => w.id === id); }
}
const desks = screens.map((_, n) => new Desk((st.desks || [])[n] || { id: 900 + n }));
function desktops() { return desks.slice(); }
function desktopForScreen(n) { return desks[n] || null; }
try { (function () { eval(fs.readFileSync(scriptFile, "utf8")); })(); }
catch (e) { process.stderr.write("Error org.freedesktop.DBus.Error.Failed: " + e.message + "\n"); process.exit(1); }
st.panels = live.map(p => ({ id: p.id, props: Object.fromEntries(PROPS.map(k => [k, p[k]])),
  ws: p.ws.map(w => ({ id: w.id, type: w.type, cfg: w.cfg })), order: p.order }));
st.desks = desks.map(k => ({ id: k.id, ws: k.ws.map(w => ({ id: w.id, type: w.type, cfg: w.cfg, geo: w.geo })) }));
st.inner = Object.fromEntries(Object.entries(inner).map(([id, c]) => [id, { cfg: c.cfg }]));
st.nextId = nextId;
fs.writeFileSync(stateFile, JSON.stringify(st));
// like Plasma: its own warnings (printError) and every print() in one text, no separator
process.stdout.write('method return\n   string "js: warning "quoted" [x]' + printed.join("") + '"\n');
JS
mkdir -p "$T/nbin"
cat > "$T/nbin/dbus-send" <<FAKE
#!/bin/sh
case "\$*" in
  *NameHasOwner*) echo "method return"; echo "   boolean true" ;;
  *dumpCurrentLayoutJS*) echo "method return"; echo "   array of bytes ["
    printf 'var layout = {};\nplasma.loadSerializedLayout(layout);\n' | od -An -v -tx1; echo "   ]" ;;
  *evaluateScript*) for a; do case "\$a" in string:*) printf '%s' "\${a#string:}" > "$T/n.js" ;; esac; done
    exec node "$T/plasma.js" "$T/desk.json" "$T/n.js" ;;
esac
FAKE
chmod +x "$T/nbin/dbus-send"
N() { PATH="$T/nbin:$PATH" "$KLS" "$@"; }
J() { node -e "const d = JSON.parse(require('fs').readFileSync(process.argv[1], 'utf8')); $2" "$1"; }
D=org.kde.plasma
# your desktop: a bottom panel whose widgets were moved around (AppletOrder differs from the
# order they were added), with private data in them; a top panel; a panel on a second screen
cat > "$T/desk.json" <<EOF
{ "apps": { "firefox.desktop": "/usr/share/applications/firefox.desktop",
            "org.kde.konsole.desktop": "/usr/share/applications/org.kde.konsole.desktop",
            "mine.desktop": "/home/test/.local/share/applications/mine.desktop" },
  "known": ["$D.kickoff", "$D.icontasks", "$D.digitalclock", "$D.weather", "$D.icon", "$D.panelspacer", "$D.systemtray", "$D.analogclock", "$D.notes"],
  "screens": [{ "width": 1920, "height": 1080 }, { "width": 1920, "height": 1080 }],
  "inner": { "950": { "cfg": { "General": { "shownItems": ["$D.volume", "chrome_status_icon_1"], "knownItems": ["$D.manage-inputmethod"] } } } },
  "desks": [ { "id": 900, "ws": [
    { "id": 901, "type": "$D.analogclock", "cfg": { "General": { "showSecondHand": true } }, "geo": { "x": 1870, "y": 100, "width": 50, "height": 50 } },
    { "id": 902, "type": "$D.notes", "cfg": { "General": { "noteId": "secret-note-1" } }, "geo": { "x": 0, "y": 0, "width": 300, "height": 200 } } ] } ],
  "panels": [
  { "id": 1, "props": { "location": "bottom", "height": 46, "floatingApplets": true }, "order": [11, 15, 17, 13, 18, 12, 19, 14, 16], "ws": [
    { "id": 11, "type": "$D.kickoff", "cfg": { "General": { "icon": "start-here", "favorites": ["applications:mine.desktop"] }, "ConfigDialog": { "DialogWidth": 800 } } },
    { "id": 12, "type": "$D.icontasks", "cfg": { "General": { "fill": true,
        "launchers": ["applications:firefox.desktop", "applications:org.kde.konsole.desktop", "file:///home/test/secret.sh", "applications:mine.desktop", "preferred://browser"] } } },
    { "id": 13, "type": "$D.digitalclock", "cfg": { "Appearance": { "showDate": true, "fontFamily": "Noto Sans",
        "selectedTimeZones": ["America/Sao_Paulo"], "customDateFormat": "/home/test/x" } } },
    { "id": 14, "type": "$D.weather", "cfg": { "General": { "location": "Sao Paulo" } } },
    { "id": 15, "type": "$D.icon", "cfg": { "General": { "url": "file:///usr/share/applications/firefox.desktop", "localPath": "/home/test/.local/share/plasma_icons/firefox.desktop" } } },
    { "id": 16, "type": "$D.icon", "cfg": { "General": { "url": "file:///home/test/.local/share/applications/mine.desktop" } } },
    { "id": 17, "type": "$D.panelspacer", "cfg": { "General": { "expanding": true } } },
    { "id": 18, "type": "$D.panelspacer", "cfg": { "General": { "expanding": true } } },
    { "id": 19, "type": "$D.systemtray", "cfg": { "": { "SystrayContainmentId": 950 } } } ] },
  { "id": 2, "props": { "location": "top", "height": 26, "lengthMode": "custom", "maximumLength": 1280, "minimumLength": 1280, "offset": 320 }, "ws": [
    { "id": 21, "type": "$D.digitalclock", "cfg": { "Appearance": { "customDateFormat": "dd/MM/yyyy" } } },
    { "id": 22, "type": "$D.icon", "cfg": { "General": { "url": "applications:org.kde.konsole.desktop" } } } ] },
  { "id": 3, "props": { "location": "bottom", "screen": 1 }, "ws": [ { "id": 31, "type": "$D.kickoff" },
    { "id": 32, "type": "$D.pager", "cfg": { "General": { "displayedText": 0, "showWindowIcons": false } } } ] },
  { "id": 4, "props": { "location": "left", "screen": -1 }, "ws": [ { "id": 41, "type": "$D.trash" } ] } ] }
EOF
E="$T/out dir/mine.json"; mkdir -p "$T/out dir"
N --export "$E" > "$T/out" || fail "export: $(cat "$T/out")"
grep -q "warning" "$T/out" && fail "export warned for a small file"
J "$E" '' || fail "exported file is not JSON"
[ -z "$(ls "$T/out dir"/*.tmp 2>/dev/null)" ] || fail "export left a temp file"
for s in Sao_Paulo "Sao Paulo" secret mine.desktop /home chrome_status favorites DialogWidth localPath noteId; do
  grep -q "$s" "$E" && fail "export leaked '$s'"
done
[ "$(J "$E" 'const t = d.panels[1]; console.log(d.panels.length, d.panels[2].screen, t.lengthMode, t.length, t.minLength, t.offset, d.panels[0].floatingApplets)')" = \
  "3 1 custom 0.667 0.667 0.167 true" ] || fail "export: every screen, custom width as shares of the edge, floating widgets"
[ "$(J "$E" 'console.log(d.panels[0].widgets.map(w => w.plugin.split(".").pop()).join(" "))')" = \
  "kickoff icon panelspacer digitalclock panelspacer icontasks systemtray weather" ] || fail "export: widget order (AppletOrder) or app icon filter"
[ "$(J "$E" 'console.log(d.panels[0].widgets[5].config.General.launchers.join(" "))')" = "applications:firefox.desktop applications:org.kde.konsole.desktop preferred://browser" ] || fail "export: pinned apps filter"
grep -q '"org.kde.plasma.manage-inputmethod"' "$E" || fail "export dropped a plugin id with a dash"
[ "$(J "$E" 'console.log(JSON.stringify(d.panels[2].widgets[1].config))')" = '{"General":{"displayedText":0,"showWindowIcons":false}}' ] || fail "export: pager settings"
[ "$(J "$E" 'console.log(d.panels[0].widgets[1].config.General.url)')" = "applications:firefox.desktop" ] || fail "export: app icon"
grep -q '"fontFamily": "Noto Sans"' "$E" && grep -q "\"$D.volume\"" "$E" || fail "export dropped safe settings"
grep -q '"customDateFormat": "dd/MM/yyyy"' "$E" || fail "export dropped a date format with slashes"
[ "$(J "$E" 'console.log(d.desktop.map(w => [w.plugin.split(".").pop(), w.x, w.y, w.w, w.h, JSON.stringify(w.config || {})].join(" ")).join(", "))')" = \
  'analogclock 1 0.097 50 50 {"General":{"showSecondHand":true}}, notes 0 0 300 200 {}' ] || fail "export: desktop widgets (place, size, settings)"
[ "$(J "$E" 'console.log(d.panels[1].widgets[1].config.General.url)')" = "applications:org.kde.konsole.desktop" ] || fail "export: app icon kept as applications:"

# import: checked by Plasma, cleaned copy kept under a name from the file name
cp "$E" "$T/Meu Layout ç.json"
[ "$(N --import "$T/Meu Layout ç.json")" = "Imported: meu-layout" ] || fail "import name"
[ "$(N --import "$T/Meu Layout ç.json")" = "Imported: meu-layout-2" ] || fail "import name clash"
cp "$E" "$T/classic.json"; [ "$(N --import "$T/classic.json")" = "Imported: classic-2" ] || fail "import must not shadow a built-in layout"
[ "$(wc -l < "$B/layouts/meu-layout.json")" = 1 ] || fail "stored layout not one line"
# never code: the file only travels as hex; bad files are refused and not kept
printf '{"format":"kde-layout-switch/1","panels":[{"location":"top","widgets":[{"plugin":"\\"); panels()[0].remove(); (\\""}]}]}' > "$T/evil.json"
N --import "$T/evil.json" >/dev/null || fail "import of a panel without valid widgets"
grep -qF 'remove(); (' "$T/n.js" && fail "file text reached the Plasma script"
grep -q 'remove' "$B/layouts/evil.json" && fail "invalid widget kept"
printf '{"x": 1}' > "$T/junk.json"
if N --import "$T/junk.json" > "$T/out" 2>&1; then fail "junk imported"; fi
grep -q "not a layout file" "$T/out" && [ ! -e "$B/layouts/junk.json" ] || fail "junk: message or leftover"
head -c 40000 /dev/zero | tr '\0' ' ' > "$T/big.json"
if N --import "$T/big.json" >/dev/null 2>&1; then fail "file over 32 KB imported"; fi
if N --import "$T/nope.json" >/dev/null 2>&1; then fail "missing file imported"; fi

# the window's list: order and favorites, built-ins first by default
[ "$(N --layouts | cut -f1-3 | head -n 5 | tr '\t\n' ' ')" = "modern-dock preset 0 classic preset 0 left-dock preset 0 top-compact preset 0 classic-2 file 0 " ] || fail "--layouts default order"
N --order '*meu-layout' classic modern-dock
[ "$(N --layouts | cut -f1-3 | head -n 3 | tr '\t\n' ' ')" = "meu-layout file 1 classic preset 0 modern-dock preset 0 " ] || fail "--order / favorites"
[ "$(N --layouts | wc -l)" = 8 ] || fail "--layouts lists every layout once"
N --layouts | grep -q '^meu-layout	file	1	{"format"' || fail "--layouts file contents"
if N --order ../x >/dev/null 2>&1; then fail "bad name accepted by --order"; fi

# apply on "another computer": no weather widget, no Firefox
node -e 'const f = process.argv[1], s = JSON.parse(require("fs").readFileSync(f)); s.known = s.known.filter(k => !/weather/.test(k)); delete s.apps["firefox.desktop"]; delete s.apps["org.kde.konsole.desktop"]; s.screens = [{ width: 2560, height: 1440 }]; require("fs").writeFileSync(f, JSON.stringify(s))' "$T/desk.json"
N --dry-run meu-layout > "$T/dry" || fail "dry-run imported"
grep -q '"format"' "$T/dry" && fail "dry-run: file sent as text"
grep -q 'var DATA = "[0-9a-f]*";' "$T/dry" || fail "dry-run: no hex data"
N meu-layout > "$T/out" || fail "apply imported: $(cat "$T/out")"
grep -q "Skipped (not installed here): firefox.desktop org.kde.konsole.desktop $D.weather" "$T/out" || fail "apply: skipped list (pinned apps too): $(cat "$T/out")"
[ "$(J "$T/desk.json" 'console.log(d.panels.map(p => p.props.location + ":" + p.order.map(i => p.ws.find(w => w.id === i).type.split(".").pop()).join(",")).join(" "))')" = \
  "bottom:kickoff,panelspacer,digitalclock,panelspacer,icontasks,systemtray top:digitalclock" ] || fail "apply: panels or widget order (the Konsole icon is skipped: not installed here): $(J "$T/desk.json" 'console.log(d.panels.map(p => p.props.location + ":" + p.order.map(i => p.ws.find(w => w.id === i).type.split(".").pop()).join(",")).join(" "))')"
[ "$(J "$T/desk.json" 'const w = d.panels[0].ws; console.log(w[2].cfg.Appearance.fontFamily, w[4].cfg.General.launchers.join(","), w[1].cfg.General.expanding)')" = \
  "Noto Sans preferred://browser true" ] || fail "apply: widget settings"
[ "$(N --current)" = meu-layout ] || fail "--current after applying an imported layout"
[ "$(J "$T/desk.json" 'console.log(JSON.stringify(d.panels[0].ws.find(w => /kickoff/.test(w.type)).cfg))')" = '{}' ] ||
  fail "apply: another system's logo (start-here) written where there is none"
P() { J "$T/desk.json" 'console.log(d.panels.map(p => p.props.screen + ":" + p.props.location).join(" "))'; }
[ "$(J "$T/desk.json" 'const [b, t] = d.panels; console.log(t.props.lengthMode, t.props.maximumLength, t.props.minimumLength, t.props.offset, b.props.floatingApplets)')" = \
  "custom 1708 1708 428 true" ] || fail "apply: custom width (shares of a wider screen) or floating widgets"
[ "$(J "$T/desk.json" 'const tray = d.panels[0].ws.find(w => /systemtray/.test(w.type)), id = tray.cfg[""].SystrayContainmentId; console.log(d.inner[id].cfg.General.shownItems.join(" "))')" = "$D.volume" ] || \
  fail "apply: tray settings not in the tray's inner container"
[ "$(P)" = "0:bottom 0:top" ] || fail "apply on one screen: only the main screen's panels: $(P)"
DW() { J "$T/desk.json" 'console.log(d.desks[0].ws.map(w => w.type.split(".").pop() + "@" + w.geo.x + "," + w.geo.y + "," + w.geo.width + "x" + w.geo.height).join(" "))'; }
[ "$(DW)" = "analogclock@1870,100,50x50 notes@0,0,300x200 analogclock@2510,135,50x50 notes@0,0,300x200" ] || fail "apply: desktop widgets added next to yours, same size, same edge: $(DW)"
grep -qx "900:[0-9]*:$D.analogclock 900:[0-9]*:$D.notes" "$B/desktop" || fail "apply: added desktop widgets not kept for later"
# the next change takes them away again (a built-in layout, and Restore); yours stay
N classic >/dev/null || fail "apply built-in after imported"
[ "$(DW)" = "analogclock@1870,100,50x50 notes@0,0,300x200" ] || fail "built-in layout kept the imported desktop widgets: $(DW)"
[ -z "$(cat "$B/desktop")" ] || fail "desktop list not cleared"
# you remove the added clock and, after a new login, Plasma gives its id to a widget of yours:
# the next change keeps yours (same id, other type)
N meu-layout >/dev/null || fail "apply imported again"
clock="$(sed -n 's/^900:\([0-9]*\):org.kde.plasma.analogclock .*/\1/p' "$B/desktop")"
node -e 'const f = process.argv[1], id = Number(process.argv[2]), s = JSON.parse(require("fs").readFileSync(f));
  const w = s.desks[0].ws.find(x => x.id === id); w.type = "org.kde.plasma.notes"; w.cfg = { General: { mine: true } };
  require("fs").writeFileSync(f, JSON.stringify(s))' "$T/desk.json" "$clock"
N classic >/dev/null || fail "apply built-in after a reused id"
J "$T/desk.json" "process.exit(d.desks[0].ws.some(w => w.id === $clock && w.cfg.General && w.cfg.General.mine) ? 0 : 1)" ||
  fail "your own widget with a reused id was removed"
node -e 'const f = process.argv[1], id = Number(process.argv[2]), s = JSON.parse(require("fs").readFileSync(f));
  s.desks[0].ws = s.desks[0].ws.filter(x => x.id !== id); require("fs").writeFileSync(f, JSON.stringify(s))' "$T/desk.json" "$clock"
N meu-layout >/dev/null && N --restore >/dev/null || fail "restore after imported"
[ "$(DW)" = "analogclock@1870,100,50x50 notes@0,0,300x200" ] || fail "restore kept the imported desktop widgets: $(DW)"
[ ! -e "$B/desktop" ] || fail "restore did not clear the desktop list"
N meu-layout >/dev/null
# export again: the same file (round trip), minus what this computer does not have
N --export "$T/again.json" >/dev/null
[ "$(J "$T/again.json" 'console.log(d.panels[0].widgets.length)')" = 6 ] || fail "round trip"

# three screens here, two in the file: screen 3 gets the file's screen 2 again
node -e 'const f = process.argv[1], s = JSON.parse(require("fs").readFileSync(f)); s.screens = [{ width: 2560, height: 1440 }, { width: 1920, height: 1080 }, { width: 1280, height: 1024 }]; require("fs").writeFileSync(f, JSON.stringify(s))' "$T/desk.json"
N meu-layout >/dev/null || fail "apply on three screens"
[ "$(P)" = "0:bottom 0:top 1:bottom 2:bottom" ] || fail "three screens: $(P)"
[ "$(J "$T/desk.json" 'console.log(d.panels.slice(2).map(p => p.ws.map(w => w.type.split(".").pop()).join(",")).join(" "))')" = "kickoff kickoff" ] || fail "three screens: the last screen is not repeated"
[ "$(J "$T/desk.json" 'console.log(d.desks.map(k => k.ws.length).join(" "))')" = "4 0 0" ] || fail "three screens: desktop widgets on the wrong screens"

# delete: imported only; clears "Current"
if N --delete classic >/dev/null 2>&1; then fail "built-in layout deleted"; fi
if N --delete ../order >/dev/null 2>&1; then fail "delete outside the layouts folder"; fi
N --delete meu-layout >/dev/null && [ ! -e "$B/layouts/meu-layout.json" ] || fail "delete"
grep -q 'meu-layout$' "$B/order" && fail "delete left the name in the order (a new import would take its place)"
grep -qx classic "$B/order" || fail "delete changed the rest of the order"
[ -z "$(N --current)" ] || fail "delete did not clear --current"
grep -qx -- - "$B/current" || fail "delete: the deleted layout's panels would be taken as your own"
N --layouts | grep -q '^meu-layout	' && fail "deleted layout still listed"
# a file copied by hand into the folder (many lines) is still listed, as one line
cp "$E" "$B/layouts/by-hand.json"
N --layouts | grep -q '^by-hand	file	0	{  "format"' || fail "hand-copied layout not listed"
# an export too big for any import says so
node -e 'const f = process.argv[1], s = JSON.parse(require("fs").readFileSync(f));
  s.panels = ["top", "bottom", "left", "right"].map((loc, i) => ({ id: 500 + i, props: { location: loc },
    ws: Array.from({ length: 80 }, (_, j) => ({ id: 1000 + i * 100 + j, type: "org.kde.plasma.icontasks",
      cfg: { General: { launchers: ["preferred://browser", "preferred://filemanager"], fill: true, showToolTips: true, maxStripes: 2 } } })) }));
  require("fs").writeFileSync(f, JSON.stringify(s))' "$T/desk.json"
N --export "$T/huge.json" > "$T/out" 2>&1 || fail "big export"
[ "$(wc -c < "$T/huge.json")" -gt 32768 ] && grep -q "warning: .*too big to import" "$T/out" || fail "no warning for an export too big to import"
fi

# no arguments: opens the Plasma widget in plasmawindowed (after install)
printf '#!/bin/sh\necho "$*" > "%s/pw.log"\n' "$T" > "$T/bin/plasmawindowed"; chmod +x "$T/bin/plasmawindowed"
if "$KLS" >/dev/null 2>&1; then fail "window opened before install"; fi
mkdir -p "$XDG_DATA_HOME/plasma/plasmoids/io.github.kdelayoutswitch"
"$KLS" || fail "window"
grep -qx io.github.kdelayoutswitch "$T/pw.log" || fail "plasmawindowed not started with the widget"

# the widget id, the commands it runs and the layout list must match the script
Q=plasmoid/contents/ui/main.qml
grep -q '"Id": "io.github.kdelayoutswitch"' plasmoid/metadata.json || fail "widget id"
# never a desktop/panel widget: hidden from "Add Widgets", and anywhere but its own window it
# shows only a note (there, Exit would close Plasma's desktop window)
grep -q '"NoDisplay": true' plasmoid/metadata.json || fail "widget shown in Add Widgets"
grep -q 'fullRepresentation: windowed ? windowContent : notHere' "$Q" && grep -q 'if (!windowed) return' "$Q" || fail "window content outside its own window"
# Plasma 6.3 plasmawindowed, first launch: no containment, form factor Planar; still its own window
grep -q '|| !Plasmoid.containment || Plasmoid.containment.pluginName === ""' "$Q" || fail "first launch without a containment shows a black window"
"$KLS" --list | while read -r l d; do grep -q "id: \"$l\".*blurb: \"$d\"" "$Q" || fail "window text for $l differs from --list"; done
grep -q -- '--restore original' "$Q" && grep -q -- '--save-original' "$Q" || fail "window commands"
for o in '--export ' '--import ' '--layouts' '--order ' '--delete '; do grep -q -- "$o" "$Q" || fail "window: no $o"; done
grep -q 'FileDialog.SaveFile' "$Q" && grep -q 'FileDialog.OpenFile' "$Q" || fail "window: native file dialogs"
grep -q 'textFormat: Text.PlainText   // may hold file names' "$Q" || fail "window: status must be plain text"
# closing the window kills the running script: the title bar's close waits too, like Exit and Esc
grep -q 'target: content.Window.window' "$Q" && grep -q 'function onClosing(close) { if (root.busy) close.accepted = false }' "$Q" || fail "window closes during an action"
# every text shown through tr() is translated, and every language has the same texts
TR=plasmoid/contents/ui/translations.js
grep -q 'import "translations.js" as Translations' "$Q" || fail "window: translations not imported"
grep -o 'tr("[^"]*"' "$Q" | sed 's/^tr(//' | sort -u | while read -r s; do
  grep -qF "$s: \"" "$TR" || fail "no translation for $s"
done
# errors the window translates: the script must still print them word for word
for e in "Plasma is not running" "no saved panels found"; do
  grep -qF "die \"$e\"" "$KLS" && grep -qF "\"$e\": " "$TR" || fail "translated error changed: $e"
done
if command -v node >/dev/null; then
  { sed 1d "$TR"; echo 'module.exports = { texts, pick };'; } > "$T/tr.js"
  node -e '
const { texts, pick } = require(process.argv[1]); const keys = o => Object.keys(o).sort().join("|")
for (const l in texts) if (keys(texts[l]) !== keys(texts.pt)) throw new Error("texts differ: " + l)
const same = (a, b) => { if (a !== b) throw new Error("pick") }
same(pick({ uiLanguages: ["de-DE", "en-US"], name: "en_US" }), texts.de)
same(pick({ uiLanguages: ["en-US", "pt-BR"], name: "pt_BR" })["Apply"], undefined)
same(pick({ uiLanguages: ["ja-JP"], name: "es_ES" }), texts.es)
same(pick({ name: "C" })["Apply"], undefined)' "$T/tr.js" || fail "translations"
fi

# install / uninstall leave nothing behind (also the old link handler)
H="$T/ihome"; mkdir -p "$H/.local/share/applications"; : > "$H/.local/share/applications/kde-layout-switch-url.desktop"
HOME="$H" XDG_DATA_HOME="$H/.local/share" sh install.sh >/dev/null || fail "install"
[ -f "$H/.local/share/plasma/plasmoids/io.github.kdelayoutswitch/contents/ui/main.qml" ] || fail "widget not installed"
[ ! -e "$H/.local/share/applications/kde-layout-switch-url.desktop" ] || fail "old link handler left"
HOME="$H" XDG_DATA_HOME="$H/.local/share" sh install.sh --uninstall >/dev/null
[ -z "$(find "$H" -type f)" ] || fail "uninstall left files: $(find "$H" -type f)"

echo "all tests passed"
