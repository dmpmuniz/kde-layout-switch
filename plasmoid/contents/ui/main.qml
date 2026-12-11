// Panel Layout window. Runs inside plasmawindowed (part of Plasma 6); every action
// calls the kde-layout-switch script, so all logic and backups stay in one place.
// The previews use the same icons the real widgets show, so they follow your theme.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs   // Import / Export: the system's own file dialog (KDE's in Plasma)
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    // plasmawindowed opens the window at this size (it reads the PlasmoidItem's Layout).
    // Never taller than ~80% of the screen, so the buttons fit on small (768p) screens.
    readonly property int screenHeight: Screen.height > 0 ? Screen.height : 1080
    readonly property int screenWidth: Screen.width > 0 ? Screen.width : 1920
    Layout.minimumWidth: windowed ? Math.min(Kirigami.Units.gridUnit * 48, Math.round(screenWidth * 0.8)) : Kirigami.Units.gridUnit * 14
    Layout.minimumHeight: windowed ? Math.min(Kirigami.Units.gridUnit * 39, Math.round(screenHeight * 0.8)) : Kirigami.Units.gridUnit * 4

    // Only in its own window (plasmawindowed sets the form factor Application). Added as a
    // widget to the desktop or a panel, its window is Plasma's own: Exit would close the
    // desktop. metadata.json hides it from "Add Widgets"; this covers one added before.
    // Plasma 6.3 plasmawindowed, first launch (no saved state): no containment and form
    // factor Planar, so also count "no containment" as a window (plasmashell always has one).
    readonly property bool windowed: Plasmoid.formFactor === PlasmaCore.Types.Application
        || !Plasmoid.containment || Plasmoid.containment.pluginName === ""

    // fixed path written by install.sh; only fixed words from `layouts` are appended
    readonly property string cli: '"$HOME/.local/bin/kde-layout-switch"'
    property string selected: "modern-dock"
    property string current: ""     // layout applied by this app, from --current
    property string wallpaper: ""   // your wallpaper image, from --wallpaper
    property bool busy: false
    property string status: tr("Pick a layout, then Apply. Restore brings back your own panels.")
    property string doneText: ""
    property bool failed: false

    // same order and short texts as `kde-layout-switch --list`
    readonly property var layouts: [
        { id: "modern-dock", name: "Modern", blurb: "Top bar and a dock at the bottom" },
        { id: "classic", name: "Classic", blurb: "One panel at the bottom" },
        { id: "left-dock", name: "Side dock", blurb: "Top bar and a dock on the left" },
        { id: "top-compact", name: "Compact", blurb: "One slim panel at the top" }
    ]
    // every card, in your order, favorites first: { id, file (imported), fav, data (the file) };
    // the built-ins until --layouts answers
    property var entries: layouts.map(l => ({ id: l.id, file: false, fav: false, data: null }))
    property int columns: 2             // of the grid, for the arrow keys
    property bool ordering: false       // an --order is running: one at a time, so the newest is saved last
    property string nextOrder: ""       // the newest order, not sent yet
    readonly property int index: entries.findIndex(e => e.id === selected)
    function preset(id) { return layouts.find(l => l.id === id) }
    // imported layouts are named after their file: "my-dock" -> "My dock"
    function title(e) {
        const p = preset(e.id)
        return p ? tr(p.name) : e.id.charAt(0).toUpperCase() + e.id.slice(1).replace(/-/g, " ")
    }
    function blurb(e) {
        const p = preset(e.id)
        if (p) return tr(p.blurb)
        const n = e.data.panels.length
        const w = e.data.panels.reduce((sum, q) => sum + q.widgets.filter(x => x.plugin !== "org.kde.plasma.panelspacer").length, 0)
            + (e.data.desktop || []).length
        const screens = new Set(e.data.panels.concat(e.data.desktop || []).map(q => q.screen || 0)).size
        return tr(n === 1 ? "1 panel, %1 widgets" : "%2 panels, %1 widgets", w, n) + (screens > 1 ? ", " + tr("%1 screens", screens) : "")
    }

    // shortcut: Portuguese only, in this file; for more languages move to i18n() + .po catalogs
    readonly property bool pt: Qt.locale().name.indexOf("pt") === 0
    readonly property var ptText: ({
        "Pick a layout, then Apply. Restore brings back your own panels.": "Escolha um layout e clique em Aplicar. Restaurar traz seus painéis de volta.",
        "Modern": "Moderno", "Classic": "Clássico", "Side dock": "Dock lateral", "Compact": "Compacto",
        "Top bar and a dock at the bottom": "Barra no topo e dock embaixo",
        "One panel at the bottom": "Um painel embaixo",
        "Top bar and a dock on the left": "Barra no topo e dock à esquerda",
        "One slim panel at the top": "Um painel fino no topo",
        "Current": "Atual", "Restore": "Restaurar", "Apply": "Aplicar", "Exit": "Sair",
        "Applying %1…": "Aplicando %1…", "%1 applied.": "%1 aplicado.",
        "Restoring your own panels…": "Restaurando seus painéis…",
        "Your own panels are back.": "Seus painéis estão de volta.",
        "Your own panels were saved. Restore brings them back.": "Seus painéis foram salvos. Restaurar traz eles de volta.",
        "Bring back the panels you had before using this app": "Traz de volta os painéis que você tinha antes de usar este app",
        "Import": "Importar", "Export": "Exportar",
        "Add a layout file someone shared": "Adiciona um arquivo de layout que alguém compartilhou",
        "Save your current panels to a file to share": "Salva seus painéis atuais num arquivo para compartilhar",
        "Export layout": "Exportar layout", "Import layout": "Importar layout", "Layout files": "Arquivos de layout",
        "Exporting…": "Exportando…", "Importing…": "Importando…", "Deleting…": "Excluindo…",
        "Layout saved to %1.": "Layout salvo em %1.",
        "%1 imported.": "%1 importado.", "%1 deleted.": "%1 excluído.",
        "Not installed here, left out: %1": "Não instalado aqui, ficou de fora: %1",
        "1 panel, %1 widgets": "1 painel, %1 widgets", "%2 panels, %1 widgets": "%2 painéis, %1 widgets", "%1 screens": "%1 telas",
        "Add to favorites": "Favoritar", "Remove from favorites": "Remover dos favoritos",
        "Move back": "Mover para trás", "Move forward": "Mover para frente",
        "Open Panel Layout from the app menu. You can remove this widget.": "Abra o Panel Layout pelo menu de aplicativos. Você pode remover este widget.",
        "Delete…": "Excluir…", "Delete layout?": "Excluir layout?", "Delete": "Excluir",
        "“%1” leaves the list. Your panels stay as they are.": "“%1” sai da lista. Seus painéis continuam como estão.", "Cancel": "Cancelar", "More": "Mais"
    })
    function tr(s, a, b) {
        const t = pt && ptText[s] ? ptText[s] : s
        return t.replace("%1", a === undefined ? "%1" : a).replace("%2", b === undefined ? "%2" : b)
    }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            const out = (data["stdout"] || "").trim()
            const ok = data["exit code"] === 0
            const is = option => source.indexOf(root.cli + " " + option) === 0   // never matches a file name
            if (is("--layouts")) { root.setEntries(data["stdout"] || ""); return }
            if (is("--order")) { root.sendOrder(); return }
            if (is("--current")) { root.current = out; return }
            if (is("--wallpaper")) { root.wallpaper = out ? "file://" + out.split("/").map(encodeURIComponent).join("/") : ""; return }
            // errors and warnings (backup too big to restore) are shown as the script wrote them
            const warn = out.indexOf("warning:") >= 0
            const text = out.replace(/kde-layout-switch: /g, "").replace(/\n/g, " ")
            root.busy = false
            if (is("--save-original")) {   // says something only the first time
                if (out) { root.failed = !ok || warn; root.status = ok && !warn ? root.tr(out) : text }
                return
            }
            let done = root.doneText
            if (ok && is("--import")) {   // the new card is selected
                root.selected = out.replace(/^Imported: /, "")
                done = root.tr("%1 imported.", root.title({ id: root.selected }))
            }
            const skipped = /^Skipped[^:]*: (.*)$/m.exec(out)
            if (skipped) done += " " + root.tr("Not installed here, left out: %1", skipped[1])
            root.failed = !ok || warn
            root.status = ok && !warn ? done : text
            root.refresh()
        }
    }
    // single quotes for the shell (file names from the file dialog may hold anything)
    function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function localPath(url) { return decodeURIComponent(String(url).replace(/^file:\/\//, "")) }
    function run(args, waitText, okText) {
        busy = true
        failed = false
        status = waitText
        doneText = okText
        shell.connectSource(cli + " " + args + " 2>&1")
    }
    function refresh() {
        shell.connectSource(cli + " --current 2>/dev/null")
        shell.connectSource(cli + " --layouts 2>/dev/null")
    }
    function applySelected() {
        if (busy || index < 0) return
        const name = title(entries[index])
        run(shq(selected), tr("Applying %1…", name), tr("%1 applied.", name))
    }
    function restore() {
        if (busy) return
        run("--restore original", tr("Restoring your own panels…"), tr("Your own panels are back."))
    }
    function importFrom(url) { run("--import " + shq(localPath(url)), tr("Importing…"), "") }
    function exportTo(url) {
        const path = localPath(url)
        run("--export " + shq(path), tr("Exporting…"), tr("Layout saved to %1.", path.split("/").pop()))
    }
    function deleteEntry(e) {
        if (e && !busy && e.file) run("--delete " + shq(e.id), tr("Deleting…"), tr("%1 deleted.", title(e)))
    }
    // --layouts: "name<TAB>preset|file<TAB>favorite<TAB>file contents", one line each
    function setEntries(text) {
        if (ordering) return   // a list read before your last move or favorite was saved
        const list = []
        for (const line of text.split("\n")) {
            const f = line.split("\t")
            if (f.length < 4) continue
            let data = null
            if (f[1] === "file") {
                try { data = JSON.parse(f[3]) } catch (e) { continue }
                if (!data || !Array.isArray(data.panels) || !data.panels.every(p => p && Array.isArray(p.widgets))) continue
            }
            list.push({ id: f[0], file: f[1] === "file", fav: f[2] === "1", data: data })
        }
        if (!list.length) return
        entries = list.filter(e => e.fav).concat(list.filter(e => !e.fav))
        if (index < 0) selected = entries[0].id
    }
    // order and favorites (favorites first) are kept by the script, in one small text file
    function saveOrder(list) {
        entries = list.filter(e => e.fav).concat(list.filter(e => !e.fav))
        nextOrder = entries.map(e => shq((e.fav ? "*" : "") + e.id)).join(" ")
        if (!ordering) sendOrder()
    }
    function sendOrder() {   // also when the last --order answered: sends the newest, if any
        ordering = nextOrder !== ""
        if (ordering) shell.connectSource(cli + " --order " + nextOrder + " 2>/dev/null")
        else shell.connectSource(cli + " --layouts 2>/dev/null")   // all saved: the lists skipped meanwhile
        nextOrder = ""
    }
    function toggleFav(id) { saveOrder(entries.map(e => e.id === id ? Object.assign({}, e, { fav: !e.fav }) : e)) }
    // a card moves only among its own group (favorites or not)
    function canMove(step) {
        const j = index + step
        return index >= 0 && j >= 0 && j < entries.length && entries[j].fav === entries[index].fav
    }
    function moveEntry(step) {
        if (!canMove(step)) return
        const list = entries.slice()
        list[index] = entries[index + step]
        list[index + step] = entries[index]
        saveOrder(list)
    }
    // keyboard: arrows move in the grid
    function move(step) {
        const i = index + step
        if (i >= 0 && i < entries.length) selected = entries[i].id
    }
    // the grid: as many columns as make the previews largest (2×2, 3×2, 3×3, 4×3, ...),
    // like an app grid; below the smallest useful preview, fixed columns and scrolling
    readonly property real minPreview: Kirigami.Units.gridUnit * 9
    readonly property real cardText: Kirigami.Units.gridUnit * 3     // name and one line below
    readonly property real cardPad: Kirigami.Units.largeSpacing * 2
    function fit(n, w, h) {
        const gap = Kirigami.Units.largeSpacing
        let best = { cols: 2, size: 0 }
        for (let c = 1; c <= Math.min(Math.max(n, 2), 8); c++) {
            const r = Math.ceil(n / c)
            const size = Math.min((w - (c - 1) * gap) / c - cardPad, ((h - (r - 1) * gap) / r - cardPad - cardText) * 1.6)
            if (size > best.size) best = { cols: c, size: size }
        }
        if (best.size >= minPreview) return best
        const c = Math.max(1, Math.floor((w + gap) / (minPreview + cardPad + gap)))
        return { cols: c, size: (w - (c - 1) * gap) / c - cardPad }
    }
    Component.onCompleted: {
        if (!windowed) return
        // the first time the window opens, keep the user's own panels (does nothing later);
        // busy until then, so Restore never runs before original.js exists
        busy = true
        shell.connectSource(cli + " --save-original 2>&1")
        shell.connectSource(cli + " --wallpaper 2>/dev/null")
        refresh()
    }

    // ---- preview pieces: one per widget the script puts in a panel ----

    // a panel: your theme's colors, a bit see-through like Plasma's adaptive panels
    // (opaque: the Side dock's panels, like Ubuntu's)
    component PanelBox: Rectangle {
        property bool opaque: false
        color: Qt.alpha(Kirigami.Theme.backgroundColor, opaque ? 1 : 0.88)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
    }
    component Ico: Kirigami.Icon {
        property real size: 16
        implicitWidth: size
        implicitHeight: size
    }
    // pinned apps (preferred://browser, filemanager, Konsole, System Settings);
    // the browser shows its own icon in the dock (Firefox on Fedora)
    component Pinned: Repeater {
        model: ["firefox", "system-file-manager", "utilities-terminal", "preferences-system"]
        Ico {
            required property string modelData
            source: modelData
            fallback: "internet-web-browser"
            size: parent ? parent.iconSize : 16
            Layout.alignment: Qt.AlignCenter
        }
    }
    component Tray: RowLayout {
        property real size: 16
        property bool bell: true   // the top bars show the bell next to the clock instead
        spacing: size * 0.5
        Ico { source: "notifications"; size: parent.size; visible: parent.bell }
        Ico { source: "audio-volume-high"; size: parent.size }
        Ico { source: "network-wireless"; size: parent.size }
    }
    // top bars: "Tue 8 Dec  10:30" on one line; classic: time over the short date
    component Clock: QQC2.Label {
        property real size: 16
        property bool twoLines: false
        readonly property date sample: new Date(2026, 11, 8, 10, 30)
        readonly property string time: Qt.locale().toString(sample, Qt.locale().timeFormat(Locale.ShortFormat).replace(/:ss/, ""))
        text: twoLines ? time + "\n" + Qt.locale().toString(sample, Qt.locale().dateFormat(Locale.ShortFormat))
                       : Qt.locale().toString(sample, "ddd d MMM") + "  " + time
        horizontalAlignment: Text.AlignHCenter
        lineHeight: 0.9
        font.pixelSize: size * 0.55
        color: Kirigami.Theme.textColor
    }
    // launchers: the distribution's logo (start-here), else the KDE symbol, like the real widget
    component Launcher: Ico { source: "start-here"; fallback: "start-here-kde-symbolic" }
    component Leave: Ico { source: "system-log-out" }   // opens the logout screen: log out, restart, shut down
    component AppMenu: QQC2.Label {   // the global menu shows the active app's menu
        property real size: 16
        text: "File   Edit   View"
        font.pixelSize: size * 0.55
        color: Kirigami.Theme.textColor
    }
    // an app window: one in front (active), one behind
    component AppWindow: Rectangle {
        property bool active: true
        property real bar: 10
        radius: 3
        color: active ? "#f6f7f8" : "#e4e6e9"
        border.width: 1; border.color: "#33000000"
        Rectangle { width: parent.width; height: parent.bar; radius: 3; color: parent.active ? "#d9dde2" : "#cfd3d8" }
    }

    // one widget of an imported layout, drawn with the same pieces as the built-in previews
    readonly property var pieceIcons: ({
        kickoff: ["start-here"], kicker: ["start-here"], kickerdash: ["start-here"],
        trash: ["user-trash"], showdesktop: ["user-desktop-symbolic"], minimizeall: ["user-desktop-symbolic"],
        lock_logout: ["system-log-out"], notifications: ["notifications"], pager: ["virtual-desktops"],
        digitalclock: [], systemtray: [], appmenu: [], panelspacer: [], marginsseparator: []
    })
    // desktop widgets: one icon each
    readonly property var deskIcons: ({
        analogclock: "preferences-system-time", digitalclock: "preferences-system-time", notes: "view-pim-notes",
        weather: "weather-few-clouds", folder: "folder", "systemmonitor": "utilities-system-monitor",
        mediaframe: "image-x-generic", calendar: "view-calendar"
    })
    function appIcon(id) {   // "applications:org.kde.konsole.desktop" -> icon "org.kde.konsole"
        const m = /^applications:(.*)\.desktop$/.exec(id)
        return m ? m[1] : ({ "preferred://browser": "firefox", "preferred://filemanager": "system-file-manager" })[id] || "application-x-executable"
    }
    component Piece: GridLayout {
        id: piece
        required property var modelData
        property real size: 16
        property bool vertical: false
        readonly property string kind: String(modelData.plugin).replace("org.kde.plasma.", "")
        readonly property var cfg: (modelData.config && (modelData.config.General || modelData.config.Appearance)) || ({})
        readonly property bool grow: kind === "panelspacer" && cfg.expanding !== false   // flexible spacer
        readonly property var icons: kind === "icontasks" || kind === "taskmanager" ? (cfg.launchers || []).map(root.appIcon)
            : kind === "icon" ? [root.appIcon(cfg.url || "")]
            : root.pieceIcons[kind] || ["plasma"]   // a widget without its own piece
        flow: vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rowSpacing: size * 0.2
        columnSpacing: rowSpacing
        Layout.fillWidth: grow && !vertical
        Layout.fillHeight: grow && vertical
        Layout.alignment: Qt.AlignCenter
        Item { visible: piece.kind === "panelspacer" && !piece.grow; implicitWidth: piece.size * 0.1; implicitHeight: implicitWidth }
        // clock and tray are drawn in a row: left out of side panels, where they would be cut
        Clock { visible: piece.kind === "digitalclock" && !piece.vertical; size: piece.size }
        Tray { visible: piece.kind === "systemtray" && !piece.vertical; size: piece.size * 0.45 }
        AppMenu { visible: piece.kind === "appmenu"; size: piece.size }
        Repeater {
            model: piece.icons
            Ico {
                required property string modelData
                source: modelData
                fallback: modelData === "start-here" ? "start-here-kde-symbolic" : "application-x-executable"
                size: piece.size * 0.6
            }
        }
    }

    // a desktop (16:10) with your wallpaper and the chosen layout drawn on it
    component Preview: Rectangle {
        id: pv
        property string which
        property var file: null   // an imported layout: the file
        radius: Kirigami.Units.cornerRadius
        clip: true
        gradient: Gradient {   // shown when the wallpaper is unknown
            GradientStop { position: 0; color: "#1d4f8c" }
            GradientStop { position: 1; color: "#3a2f6e" }
        }
        Image {
            anchors.fill: parent
            source: root.wallpaper
            sourceSize.width: 640   // small copy: enough for a preview, light on memory
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        // an imported layout's desktop widgets, behind the windows: same place (share of the
        // free space) and size, on a 1920 px wide screen
        Repeater {
            // the main screen only (not a JS Array any more once in a QML property: no isArray)
            model: pv.file && pv.file.desktop ? pv.file.desktop.filter(w => !(w.screen > 0)) : []
            Rectangle {
                required property var modelData
                width: Math.max(modelData.w * pv.width / 1920, 6)
                height: Math.max(modelData.h * pv.width / 1920, 6)
                x: modelData.x * (pv.width - width)
                y: modelData.y * (pv.height - height)
                radius: Math.min(width, height) * 0.2
                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.75)
                Ico {
                    anchors.centerIn: parent
                    size: Math.min(parent.width, parent.height) * 0.6
                    source: root.deskIcons[String(parent.modelData.plugin).replace("org.kde.plasma.", "").split(".")[0]] || "plasma"
                    fallback: "application-x-executable"
                }
            }
        }

        readonly property real dock: height * 0.14         // docks and the classic panel
        // same proportions as the real panels: top bars 26 : 56, compact 30 : 56
        readonly property real bar: dock * (which === "top-compact" ? 30 : 26) / 56
        readonly property bool hasTop: which !== "classic"
        readonly property real dockLeft: which === "left-dock" ? dock : 0

        AppWindow {
            active: false; bar: pv.bar * 0.8
            x: pv.dockLeft + pv.width * 0.32; y: pv.height * (pv.hasTop ? 0.16 : 0.1)
            width: pv.width * 0.5; height: pv.height * 0.42
        }
        AppWindow {
            bar: pv.bar * 0.8
            x: pv.dockLeft + pv.width * 0.12; y: pv.height * (pv.hasTop ? 0.26 : 0.2)
            width: pv.width * 0.5; height: pv.height * 0.45
        }

        // top bar of Modern (GNOME: launcher) and Side dock (Ubuntu: app menu), with the clock
        // and the bell centered on the screen. It spans the full width; the side dock
        // starts below it (KWin's rule)
        PanelBox {
            visible: pv.which === "modern-dock" || pv.which === "left-dock"
            opaque: pv.which === "left-dock"
            width: pv.width; height: pv.bar
            RowLayout {   // left
                anchors.left: parent.left; anchors.leftMargin: pv.bar * 0.35
                anchors.verticalCenter: parent.verticalCenter
                spacing: pv.bar * 0.55
                Launcher { size: pv.bar * 0.73; visible: pv.which === "modern-dock" }
                AppMenu { size: pv.bar; visible: pv.which === "left-dock" }
            }
            RowLayout {   // middle (Plasma's two flexible spacers center it)
                anchors.centerIn: parent
                spacing: pv.bar * 0.4
                Clock { size: pv.bar }
                Ico { source: "notifications"; size: pv.bar * 0.6 }
            }
            RowLayout {   // right
                anchors.right: parent.right; anchors.rightMargin: pv.bar * 0.35
                anchors.verticalCenter: parent.verticalCenter
                spacing: pv.bar * 0.55
                Tray { size: pv.bar * 0.6; bell: false }
                Leave { size: pv.bar * 0.6 }
            }
        }

        // Compact: one slim top panel; open windows only (no pinned apps)
        PanelBox {
            visible: pv.which === "top-compact"
            width: pv.width; height: pv.bar
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: pv.bar * 0.35; anchors.rightMargin: pv.bar * 0.35
                spacing: pv.bar * 0.55   // Plasma 4px + the 2px gap the script adds
                Launcher { size: pv.bar * 0.73 }
                Ico { source: "firefox"; fallback: "internet-web-browser"; size: pv.bar * 0.73 }   // open windows
                Ico { source: "system-file-manager"; size: pv.bar * 0.73 }
                Item { Layout.fillWidth: true }
                Tray { size: pv.bar * 0.6 }
                Clock { size: pv.bar }
                Leave { size: pv.bar * 0.6 }
            }
        }

        // Modern: floating dock, only as wide as its icons, away from the edge, with a soft
        // shadow (two see-through rounded layers: no shaders, works with software rendering)
        Repeater {
            model: pv.which === "modern-dock" ? [3, 1.5] : []
            Rectangle {
                required property real modelData
                x: modernDock.x - modelData; y: modernDock.y - modelData + 2
                width: modernDock.width + 2 * modelData; height: modernDock.height + 2 * modelData
                radius: modernDock.radius + modelData
                color: Qt.rgba(0, 0, 0, 0.12)
            }
        }
        PanelBox {
            id: modernDock
            visible: pv.which === "modern-dock"
            radius: height * 0.25
            height: pv.dock
            width: modernRow.implicitWidth + pv.dock * 0.4
            anchors.horizontalCenter: pv.horizontalCenter
            y: pv.height - height - pv.dock * 0.25
            RowLayout {
                id: modernRow
                readonly property real iconSize: pv.dock * 0.7
                anchors.centerIn: parent
                spacing: pv.dock * 0.22
                Pinned {}
                Ico { source: "user-trash"; size: modernRow.iconSize }
            }
        }

        // Classic: full-width bottom panel
        PanelBox {
            visible: pv.which === "classic"
            width: pv.width; height: pv.dock * 0.8
            y: pv.height - height
            RowLayout {
                readonly property real iconSize: pv.dock * 0.55
                anchors.fill: parent
                anchors.leftMargin: pv.dock * 0.2; anchors.rightMargin: pv.dock * 0.15
                spacing: pv.dock * 0.28
                Launcher { size: pv.dock * 0.55 }
                Pinned {}
                Item { Layout.fillWidth: true }
                Tray { size: pv.dock * 0.35 }
                Clock { size: pv.dock * 0.55; twoLines: true }
                Ico { source: "user-desktop-symbolic"; size: pv.dock * 0.35 }
            }
        }

        // Side dock: right below the top panel (KWin gives full-width panels the corner),
        // fullscreen launcher first, apps, trash at the bottom
        PanelBox {
            visible: pv.which === "left-dock"
            opaque: true
            y: pv.bar - 1
            width: pv.dock; height: pv.height - y
            ColumnLayout {
                readonly property real iconSize: pv.dock * 0.65
                anchors.fill: parent
                anchors.topMargin: pv.dock * 0.2; anchors.bottomMargin: pv.dock * 0.2
                spacing: pv.dock * 0.22
                Launcher { size: pv.dock * 0.65; Layout.alignment: Qt.AlignHCenter }
                Pinned {}
                Item { Layout.fillHeight: true }
                Ico { source: "user-trash"; size: pv.dock * 0.65; Layout.alignment: Qt.AlignHCenter }
            }
        }

        // an imported layout: its panels as in the file (edge, thickness, floating, fit),
        // widgets in their order; a full-width top panel takes the corner (KWin's rule)
        readonly property real px: height * 0.0025   // same scale as above: a 56px dock = 14%
        readonly property var mainPanels: file ? file.panels.filter(p => !(p.screen > 0)) : []   // the main screen's
        readonly property real topBar: Math.max(0, ...mainPanels.filter(p => p.location === "top" && p.lengthMode === "fill").map(p => p.height * px))
        Repeater {
            model: pv.mainPanels
            PanelBox {
                id: fp
                required property var modelData
                readonly property bool vertical: modelData.location === "left" || modelData.location === "right"
                readonly property bool fit: modelData.lengthMode === "fit"
                readonly property real thick: Math.max(modelData.height * pv.px, 4)
                readonly property real gap: modelData.floating ? thick * 0.25 : 0
                readonly property real start: vertical ? pv.topBar : 0
                readonly property real room: (vertical ? pv.height - start : pv.width) - 2 * gap
                readonly property bool custom: modelData.lengthMode === "custom"   // its own share of the edge
                readonly property real length: custom ? Math.max(modelData.length * room, thick)
                    : fit ? Math.min((vertical ? pieces.implicitHeight : pieces.implicitWidth) + thick * 0.4, room) : room
                readonly property real shift: custom ? modelData.offset * room : 0
                readonly property real along: gap + Math.min(Math.max((!fit && !custom) || modelData.alignment === "left" ? shift
                    : modelData.alignment === "right" ? room - length - shift : (room - length) / 2 + shift, 0), room - length)
                opaque: modelData.opacity === "opaque"
                radius: modelData.floating ? thick * 0.25 : 0
                width: vertical ? thick : length
                height: vertical ? length : thick
                x: vertical ? (modelData.location === "left" ? gap : pv.width - thick - gap) : along
                y: vertical ? start + along : (modelData.location === "top" ? gap : pv.height - thick - gap)
                clip: true
                GridLayout {
                    id: pieces
                    anchors.fill: parent
                    anchors.margins: fp.thick * 0.2
                    flow: fp.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                    rowSpacing: fp.thick * 0.2
                    columnSpacing: rowSpacing
                    Repeater {
                        model: fp.modelData.widgets
                        Piece { size: fp.thick; vertical: fp.vertical }
                    }
                }
            }
        }
    }

    // ---- the window: 4 cards, the selection around them, the buttons below ----

    fullRepresentation: windowed ? windowContent : notHere
    Component {
        id: notHere
        QQC2.Label {
            text: root.tr("Open Panel Layout from the app menu. You can remove this widget.")
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            padding: Kirigami.Units.largeSpacing
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
        }
    }
    Component {
        id: windowContent
        ColumnLayout {
            spacing: 0
            focus: true
            // arrows: move; Ctrl+arrows: move the card; Delete: delete an imported one; Menu: card menu
            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier
                switch (event.key) {
                case Qt.Key_Left: if (ctrl) root.moveEntry(-1); else root.move(-1); break
                case Qt.Key_Right: if (ctrl) root.moveEntry(1); else root.move(1); break
                case Qt.Key_Up: root.move(-root.columns); break
                case Qt.Key_Down: root.move(root.columns); break
                case Qt.Key_Delete: deleteDialog.ask(root.entries[root.index]); break
                case Qt.Key_Menu: cardMenu.popup(); break
                case Qt.Key_Return: case Qt.Key_Enter: root.applySelected(); break
                case Qt.Key_Escape: if (!root.busy) Window.window.close(); break   // closing kills a running action
                default: return
                }
                event.accepted = true
            }

            FileDialog {
                id: exportDialog
                title: root.tr("Export layout")
                fileMode: FileDialog.SaveFile
                defaultSuffix: "json"
                nameFilters: [root.tr("Layout files") + " (*.json)"]
                onAccepted: root.exportTo(selectedFile)
            }
            FileDialog {
                id: importDialog
                title: root.tr("Import layout")
                fileMode: FileDialog.OpenFile
                nameFilters: [root.tr("Layout files") + " (*.json)"]
                onAccepted: root.importFrom(selectedFile)
            }
            // the card menu (⋮, right click or the Menu key): for the selected card
            QQC2.Menu {
                id: cardMenu
                readonly property var entry: root.entries[root.index] || null
                QQC2.MenuItem {
                    text: cardMenu.entry && cardMenu.entry.fav ? root.tr("Remove from favorites") : root.tr("Add to favorites")
                    icon.name: "favorite"
                    onTriggered: root.toggleFav(root.selected)
                }
                QQC2.MenuItem {
                    text: root.tr("Move back"); icon.name: "go-previous"
                    enabled: root.canMove(-1); onTriggered: root.moveEntry(-1)
                }
                QQC2.MenuItem {
                    text: root.tr("Move forward"); icon.name: "go-next"
                    enabled: root.canMove(1); onTriggered: root.moveEntry(1)
                }
                QQC2.MenuItem {   // the built-in layouts cannot be deleted
                    text: root.tr("Delete…"); icon.name: "edit-delete"
                    enabled: !!cardMenu.entry && cardMenu.entry.file && !root.busy
                    onTriggered: deleteDialog.ask(cardMenu.entry)
                }
            }
            // Delete asks first, in words (imported layouts only)
            QQC2.Dialog {
                id: deleteDialog
                property var entry: null
                function ask(e) { if (e && e.file && !root.busy) { entry = e; open() } }
                parent: QQC2.Overlay.overlay
                anchors.centerIn: parent
                width: Math.min(Kirigami.Units.gridUnit * 22, parent.width - Kirigami.Units.gridUnit * 2)   // fixed: wrapped text has no width of its own
                modal: true
                title: root.tr("Delete layout?")
                QQC2.Label {
                    text: deleteDialog.entry ? root.tr("“%1” leaves the list. Your panels stay as they are.", root.title(deleteDialog.entry)) : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                }
                footer: QQC2.DialogButtonBox {
                    QQC2.Button {
                        text: root.tr("Delete")
                        icon.name: "edit-delete"
                        QQC2.DialogButtonBox.buttonRole: QQC2.DialogButtonBox.AcceptRole
                    }
                    QQC2.Button {
                        text: root.tr("Cancel")
                        icon.name: "dialog-cancel"
                        QQC2.DialogButtonBox.buttonRole: QQC2.DialogButtonBox.RejectRole
                    }
                }
                onAccepted: root.deleteEntry(entry)
            }

            QQC2.ScrollView {
                id: scroller
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: Kirigami.Units.gridUnit
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
                contentWidth: availableWidth
                // floor: never a pixel taller than the view, so no scroll bar comes and goes
                readonly property var grid: root.fit(root.entries.length, availableWidth, height)
                readonly property real size: Math.floor(grid.size) - 1
                // every cell the same width, whatever the texts in it
                readonly property real cell: Math.floor((availableWidth - (grid.cols - 1) * Kirigami.Units.largeSpacing) / grid.cols)
                Binding { target: root; property: "columns"; value: scroller.grid.cols }

                GridLayout {
                    width: scroller.availableWidth
                    columns: scroller.grid.cols
                    rowSpacing: Kirigami.Units.largeSpacing
                    columnSpacing: Kirigami.Units.largeSpacing

                    Repeater {
                        model: root.entries
                        QQC2.AbstractButton {
                            id: card
                            required property var modelData
                            readonly property bool chosen: root.selected === modelData.id
                            // keyboard: the chosen card scrolls into view
                            onChosenChanged: if (chosen) {
                                const view = scroller.contentItem
                                if (y < view.contentY) view.contentY = y
                                else if (y + height > view.contentY + view.height) view.contentY = y + height - view.height
                            }
                            Layout.preferredWidth: scroller.cell
                            Layout.minimumWidth: scroller.cell
                            Layout.maximumWidth: scroller.cell
                            Layout.preferredHeight: scroller.size * 0.625 + root.cardPad + root.cardText
                            padding: Kirigami.Units.largeSpacing
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus   // the keys are handled by the window
                            onClicked: root.selected = modelData.id
                            onDoubleClicked: { root.selected = modelData.id; root.applySelected() }
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: root.title(modelData)
                            Accessible.description: root.blurb(modelData)
                            Accessible.checked: chosen
                            TapHandler {   // right click: the card menu
                                acceptedButtons: Qt.RightButton
                                onTapped: { root.selected = card.modelData.id; cardMenu.popup() }
                            }
                            QQC2.ToolButton {   // ⋮: the same menu with a left click (a left click on the card selects it)
                                anchors.top: parent.top
                                anchors.right: parent.right
                                z: 1   // above the preview
                                visible: card.hovered || card.chosen
                                icon.name: "overflow-menu"
                                display: QQC2.AbstractButton.IconOnly
                                text: root.tr("More")
                                focusPolicy: Qt.NoFocus
                                onClicked: { root.selected = card.modelData.id; cardMenu.popup(this, 0, height) }
                                QQC2.ToolTip.text: text
                                QQC2.ToolTip.visible: hovered
                                QQC2.ToolTip.delay: 500
                            }

                            contentItem: ColumnLayout {
                                spacing: Kirigami.Units.smallSpacing
                                // the picture takes the space left by the texts, as large as fits
                                // at 16:10 (sized from width AND height, so small windows still fit)
                                Item {
                                    id: frame
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Preview {
                                        which: card.modelData.id
                                        file: card.modelData.data
                                        width: Math.min(frame.width, frame.height * 1.6)
                                        height: width * 0.625
                                        anchors.centerIn: parent
                                    }
                                }
                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.topMargin: Kirigami.Units.smallSpacing
                                    spacing: Kirigami.Units.smallSpacing
                                    Ico { source: "favorite"; size: Kirigami.Units.iconSizes.small; visible: card.modelData.fav }
                                    QQC2.Label {
                                        text: root.title(card.modelData)
                                        textFormat: Text.PlainText
                                        font.bold: true
                                        elide: Text.ElideRight
                                        Layout.maximumWidth: frame.width * 0.7
                                    }
                                    QQC2.Label {   // "Current": the layout this app applied last
                                        visible: root.current === card.modelData.id
                                        text: root.tr("Current")
                                        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
                                        color: Kirigami.Theme.highlightColor
                                        leftPadding: Kirigami.Units.smallSpacing; rightPadding: leftPadding
                                        background: Rectangle {
                                            radius: height / 2
                                            color: Qt.alpha(Kirigami.Theme.highlightColor, 0.15)
                                        }
                                    }
                                }
                                QQC2.Label {
                                    text: root.blurb(card.modelData)
                                    opacity: 0.7
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.fillWidth: true   // never wider than the card (elided)
                                }
                            }
                            // like the theme grid in System Settings: no frame at rest, soft hover,
                            // highlight only on the chosen one
                            background: Rectangle {
                                radius: Kirigami.Units.cornerRadius
                                color: card.chosen ? Qt.alpha(Kirigami.Theme.highlightColor, 0.18)
                                     : card.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.06) : "transparent"
                                border.width: card.chosen ? 2 : 0
                                border.color: Kirigami.Theme.highlightColor
                            }
                        }
                    }
                }
            }

            Kirigami.Separator { Layout.fillWidth: true }

            // result of the last action on the left, the buttons on the right
            RowLayout {
                id: footer
                // narrow windows: Import and Export show only their icons
                readonly property bool narrow: width < Kirigami.Units.gridUnit * 40
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.gridUnit    // same edges as the cards
                Layout.rightMargin: Kirigami.Units.gridUnit
                Layout.topMargin: Kirigami.Units.largeSpacing
                Layout.bottomMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.largeSpacing

                QQC2.Label {
                    text: root.status
                    id: statusLabel
                    textFormat: Text.PlainText   // may hold file names
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    HoverHandler { id: statusHover }   // the whole text when it does not fit
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: statusHover.hovered && statusLabel.truncated
                    color: root.failed ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                }
                QQC2.BusyIndicator {
                    running: root.busy
                    opacity: root.busy ? 1 : 0   // keep its space, so nothing jumps
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 1.5
                    Layout.preferredHeight: Layout.preferredWidth
                }
                QQC2.Button {
                    text: root.tr("Import")
                    icon.name: "document-import"
                    display: footer.narrow ? QQC2.AbstractButton.IconOnly : QQC2.AbstractButton.TextBesideIcon
                    enabled: !root.busy
                    focusPolicy: Qt.NoFocus
                    onClicked: importDialog.open()
                    QQC2.ToolTip.text: root.tr("Add a layout file someone shared")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                }
                QQC2.Button {
                    text: root.tr("Export")
                    icon.name: "document-export"
                    display: footer.narrow ? QQC2.AbstractButton.IconOnly : QQC2.AbstractButton.TextBesideIcon
                    enabled: !root.busy
                    focusPolicy: Qt.NoFocus
                    onClicked: exportDialog.open()
                    QQC2.ToolTip.text: root.tr("Save your current panels to a file to share")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                }
                QQC2.Button {
                    text: root.tr("Restore")
                    icon.name: "edit-undo"
                    enabled: !root.busy
                    focusPolicy: Qt.NoFocus
                    onClicked: root.restore()
                    QQC2.ToolTip.text: root.tr("Bring back the panels you had before using this app")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                }
                QQC2.Button {
                    text: root.tr("Apply")
                    icon.name: "dialog-ok-apply"
                    highlighted: true
                    enabled: !root.busy
                    focusPolicy: Qt.NoFocus
                    onClicked: root.applySelected()
                }
                QQC2.Button {
                    text: root.tr("Exit")
                    icon.name: "application-exit"
                    enabled: !root.busy   // closing the window would kill a running action
                    focusPolicy: Qt.NoFocus
                    onClicked: Window.window.close()   // last window closed: plasmawindowed quits
                }
            }
        }
    }
}
