// Panel Layout window. Runs inside plasmawindowed (part of Plasma 6); every action
// calls the kde-layout-switch script, so all logic and backups stay in one place.
// The previews use the same icons the real widgets show, so they follow your theme.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    // plasmawindowed opens the window at this size (it reads the PlasmoidItem's Layout).
    // Never taller than ~80% of the screen, so the buttons fit on small (768p) screens.
    readonly property int screenHeight: Screen.height > 0 ? Screen.height : 1080
    readonly property int screenWidth: Screen.width > 0 ? Screen.width : 1920
    Layout.minimumWidth: Math.min(Kirigami.Units.gridUnit * 48, Math.round(screenWidth * 0.8))
    Layout.minimumHeight: Math.min(Kirigami.Units.gridUnit * 39, Math.round(screenHeight * 0.8))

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
    readonly property int index: layouts.findIndex(l => l.id === selected)
    readonly property var chosen: layouts[index]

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
        "Bring back the panels you had before using this app": "Traz de volta os painéis que você tinha antes de usar este app"
    })
    function tr(s, arg) {
        const t = pt && ptText[s] ? ptText[s] : s
        return arg === undefined ? t : t.replace("%1", arg)
    }

    P5Support.DataSource {
        id: shell
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            const out = (data["stdout"] || "").trim()
            const ok = data["exit code"] === 0
            if (source.indexOf("--current") >= 0) { root.current = out; return }
            if (source.indexOf("--wallpaper") >= 0) { root.wallpaper = out ? "file://" + out.split("/").map(encodeURIComponent).join("/") : ""; return }
            // errors and warnings (backup too big to restore) are shown as the script wrote them
            const warn = out.indexOf("warning:") >= 0
            const text = out.replace(/kde-layout-switch: /g, "").replace(/\n/g, " ")
            root.busy = false
            if (source.indexOf("--save-original") >= 0) {   // says something only the first time
                if (out) { root.failed = !ok || warn; root.status = ok && !warn ? root.tr(out) : text }
                return
            }
            root.failed = !ok || warn
            root.status = ok && !warn ? root.doneText : text
            shell.connectSource(root.cli + " --current 2>/dev/null")
        }
    }
    function run(args, waitText, okText) {
        busy = true
        failed = false
        status = waitText
        doneText = okText
        shell.connectSource(cli + " " + args + " 2>&1")
    }
    function applySelected() {
        if (busy) return
        const name = tr(chosen.name)
        run(selected, tr("Applying %1…", name), tr("%1 applied.", name))
    }
    function restore() {
        if (busy) return
        run("--restore original", tr("Restoring your own panels…"), tr("Your own panels are back."))
    }
    // keyboard: arrows move in the 2×2 grid
    function move(step) {
        const i = index + step
        if (i >= 0 && i < layouts.length) selected = layouts[i].id
    }
    Component.onCompleted: {
        // the first time the window opens, keep the user's own panels (does nothing later);
        // busy until then, so Restore never runs before original.js exists
        busy = true
        shell.connectSource(cli + " --save-original 2>&1")
        shell.connectSource(cli + " --current 2>/dev/null")
        shell.connectSource(cli + " --wallpaper 2>/dev/null")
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

    // a desktop (16:10) with your wallpaper and the chosen layout drawn on it
    component Preview: Rectangle {
        id: pv
        property string which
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
    }

    // ---- the window: 4 cards, the selection around them, the buttons below ----

    fullRepresentation: ColumnLayout {
        spacing: 0
        focus: true
        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Left: root.move(-1); break
            case Qt.Key_Right: root.move(1); break
            case Qt.Key_Up: root.move(-2); break
            case Qt.Key_Down: root.move(2); break
            case Qt.Key_Return: case Qt.Key_Enter: root.applySelected(); break
            case Qt.Key_Escape: if (!root.busy) Window.window.close(); break   // closing kills a running action
            default: return
            }
            event.accepted = true
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: Kirigami.Units.gridUnit
            columns: 2
            uniformCellWidths: true
            uniformCellHeights: true
            rowSpacing: Kirigami.Units.largeSpacing
            columnSpacing: Kirigami.Units.largeSpacing

            Repeater {
                model: root.layouts
                QQC2.AbstractButton {
                    id: card
                    required property var modelData
                    readonly property bool chosen: root.selected === modelData.id
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    padding: Kirigami.Units.largeSpacing
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus   // the keys are handled by the window
                    onClicked: root.selected = modelData.id
                    onDoubleClicked: { root.selected = modelData.id; root.applySelected() }
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: root.tr(modelData.name)
                    Accessible.description: root.tr(modelData.blurb)
                    Accessible.checked: chosen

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
                                width: Math.min(frame.width, frame.height * 1.6)
                                height: width * 0.625
                                anchors.centerIn: parent
                            }
                        }
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: Kirigami.Units.smallSpacing
                            spacing: Kirigami.Units.smallSpacing
                            QQC2.Label { text: root.tr(card.modelData.name); font.bold: true }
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
                            text: root.tr(card.modelData.blurb)
                            opacity: 0.7
                            elide: Text.ElideRight
                            Layout.maximumWidth: frame.width
                            Layout.alignment: Qt.AlignHCenter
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

        Kirigami.Separator { Layout.fillWidth: true }

        // result of the last action on the left, the three buttons on the right
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.gridUnit    // same edges as the cards
            Layout.rightMargin: Kirigami.Units.gridUnit
            Layout.topMargin: Kirigami.Units.largeSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

            QQC2.Label {
                text: root.status
                elide: Text.ElideRight
                Layout.fillWidth: true
                color: root.failed ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            }
            QQC2.BusyIndicator {
                running: root.busy
                opacity: root.busy ? 1 : 0   // keep its space, so nothing jumps
                Layout.preferredWidth: Kirigami.Units.gridUnit * 1.5
                Layout.preferredHeight: Layout.preferredWidth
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
