import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Compact per-runner / per-engine tools pane (AniShade RPG Maker & Ren'Py
// tools + Proton / Native runner options).
ColumnLayout {
    id: root

    required property var game
    required property var tools

    spacing: 10

    readonly property var rpg: (tools && tools.rpgmaker) ? tools.rpgmaker : ({})
    readonly property var renpy: (tools && tools.renpy) ? tools.renpy : ({})
    readonly property bool rpgSupported: Boolean(rpg.supported)
    readonly property bool renpySupported: Boolean(renpy.supported)
    readonly property string runner: (game && game.runner) ? game.runner : "proton"

    // --- RPG Maker MV / MZ Tools ---
    Rectangle {
        Layout.fillWidth: true
        visible: root.rpgSupported
        implicitHeight: rpgCol.implicitHeight + 20
        radius: theme.radius
        color: theme.surface
        border.width: 1
        border.color: theme.border

        ColumnLayout {
            id: rpgCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Label {
                    text: qsTr("RPG Maker %1 Plugins").arg(root.rpg.engine_variant || "MV/MZ")
                    font.pixelSize: theme.textSize
                    font.bold: true
                    color: theme.foreground
                }
                Item { Layout.fillWidth: true }
                BusyIndicator {
                    visible: backend.toolsBusy
                    running: backend.toolsBusy
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                }
            }

            // Hide Textbox (H)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: hideRow.implicitHeight + 12
                radius: Math.min(4, theme.radius)
                color: theme.background
                border.width: 1
                border.color: theme.border

                RowLayout {
                    id: hideRow
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label {
                            text: qsTr("Hide Textbox (H key)")
                            font.bold: true
                            font.pixelSize: theme.textSize - 1
                            color: theme.foreground
                        }
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Press H during dialogue to hide or show the message window.")
                            wrapMode: Text.Wrap
                            font.pixelSize: theme.textSize - 2
                            color: theme.muted
                        }
                    }

                    AppSwitch {
                        enabled: !backend.toolsBusy
                        checked: Boolean(root.rpg.plugins && root.rpg.plugins.hide_textbox && root.rpg.plugins.hide_textbox.active)
                        onToggled: function(val) { backend.toggleTool("hide_textbox", val) }
                    }
                }
            }

            // Disable Alt Skip
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: altRow.implicitHeight + 12
                radius: Math.min(4, theme.radius)
                color: theme.background
                border.width: 1
                border.color: theme.border

                RowLayout {
                    id: altRow
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label {
                            text: qsTr("Disable Alt / Alt+Tab Skip")
                            font.bold: true
                            font.pixelSize: theme.textSize - 1
                            color: theme.foreground
                        }
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Stops Alt+Tab / Alt+Enter from skipping dialogue (keeps Ctrl).")
                            wrapMode: Text.Wrap
                            font.pixelSize: theme.textSize - 2
                            color: theme.muted
                        }
                    }

                    AppSwitch {
                        enabled: !backend.toolsBusy
                        checked: Boolean(root.rpg.plugins && root.rpg.plugins.no_alt_skip && root.rpg.plugins.no_alt_skip.active)
                        onToggled: function(val) { backend.toggleTool("no_alt_skip", val) }
                    }
                }
            }

            // 100 Save Slots
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: saveRow.implicitHeight + 12
                radius: Math.min(4, theme.radius)
                color: theme.background
                border.width: 1
                border.color: theme.border

                RowLayout {
                    id: saveRow
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label {
                            text: qsTr("100 Manual Save Slots")
                            font.bold: true
                            font.pixelSize: theme.textSize - 1
                            color: theme.foreground
                        }
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Expands save screen to 100 slots (MV & MZ) with MZ crash guard.")
                            wrapMode: Text.Wrap
                            font.pixelSize: theme.textSize - 2
                            color: theme.muted
                        }
                    }

                    AppSwitch {
                        enabled: !backend.toolsBusy
                        checked: Boolean(root.rpg.plugins && root.rpg.plugins.save_slots_100 && root.rpg.plugins.save_slots_100.active)
                        onToggled: function(val) { backend.toggleTool("save_slots_100", val) }
                    }
                }
            }

            // package.json compatibility check
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: pkgRow.implicitHeight + 12
                radius: Math.min(4, theme.radius)
                color: theme.background
                border.width: 1
                border.color: theme.border

                RowLayout {
                    id: pkgRow
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label {
                            text: qsTr("NW.js package.json")
                            font.bold: true
                            font.pixelSize: theme.textSize - 1
                            color: theme.foreground
                        }
                        Label {
                            Layout.fillWidth: true
                            text: {
                                const issues = root.rpg.package_issues || []
                                if (issues.length === 0)
                                    return qsTr("OK")
                                return issues.join(" · ")
                            }
                            wrapMode: Text.Wrap
                            font.pixelSize: theme.textSize - 2
                            color: (root.rpg.package_issues && root.rpg.package_issues.length > 0)
                                   ? theme.warning : theme.success
                        }
                    }

                    AppButton {
                        text: qsTr("Apply Fixes")
                        enabled: !backend.toolsBusy && Boolean(root.rpg.package_issues && root.rpg.package_issues.length > 0)
                        onClicked: backend.fixRpgmakerPackage()
                    }
                }
            }
        }
    }

    // --- Ren'Py Mods & Tools ---
    Rectangle {
        Layout.fillWidth: true
        visible: root.renpySupported
        implicitHeight: rpCol.implicitHeight + 20
        radius: theme.radius
        color: theme.surface
        border.width: 1
        border.color: theme.border

        ColumnLayout {
            id: rpCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    text: qsTr("Ren'Py Mods")
                    font.pixelSize: theme.textSize
                    font.bold: true
                    color: theme.foreground
                }
                Item { Layout.fillWidth: true }
                BusyIndicator {
                    visible: backend.toolsBusy
                    running: backend.toolsBusy
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                }
            }

            // Universal Ren'Py Mod (URM)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: urmRow.implicitHeight + 12
                radius: Math.min(4, theme.radius)
                color: theme.background
                border.width: 1
                border.color: theme.border

                RowLayout {
                    id: urmRow
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        RowLayout {
                            spacing: 6
                            Label {
                                text: qsTr("Universal Ren'Py Mod (URM)")
                                font.bold: true
                                font.pixelSize: theme.textSize - 1
                                color: theme.foreground
                            }
                            Label {
                                visible: Boolean(root.renpy.urm && root.renpy.urm.cached_version)
                                text: root.renpy.urm ? ("v" + root.renpy.urm.cached_version) : ""
                                font.pixelSize: theme.textSize - 2
                                color: theme.muted
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Installs cached 0x52_URM.rpa into game/.")
                            wrapMode: Text.Wrap
                            font.pixelSize: theme.textSize - 2
                            color: theme.muted
                        }
                    }

                    AppSwitch {
                        enabled: !backend.toolsBusy
                        checked: Boolean(root.renpy.urm && root.renpy.urm.active)
                        onToggled: function(val) { backend.toggleTool("renpy_urm", val) }
                    }
                }
            }

            // Live Textbox Editor
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: tbCol.implicitHeight + 12
                radius: Math.min(4, theme.radius)
                color: theme.background
                border.width: 1
                border.color: theme.border

                ColumnLayout {
                    id: tbCol
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Label {
                                text: qsTr("Live Textbox Editor (Shift+T / F8)")
                                font.bold: true
                                font.pixelSize: theme.textSize - 1
                                color: theme.foreground
                            }
                            Label {
                                Layout.fillWidth: true
                                text: qsTr("In-game font, size, outline, shadow, and box opacity editor (Ren'Py 7 & 8).")
                                wrapMode: Text.Wrap
                                font.pixelSize: theme.textSize - 2
                                color: theme.muted
                            }
                        }
                        AppSwitch {
                            enabled: !backend.toolsBusy
                            checked: Boolean(root.renpy.textbox && root.renpy.textbox.active)
                            onToggled: function(val) { backend.toggleTool("renpy_textbox", val) }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        visible: Boolean(root.renpy.textbox && root.renpy.textbox.existing_settings && root.renpy.textbox.existing_settings.detected)
                        implicitHeight: warnLbl.implicitHeight + 10
                        radius: Math.min(4, theme.radius)
                        color: Qt.rgba(theme.warning.r, theme.warning.g, theme.warning.b, 0.14)
                        border.width: 1
                        border.color: Qt.rgba(theme.warning.r, theme.warning.g, theme.warning.b, 0.45)

                        Label {
                            id: warnLbl
                            anchors.fill: parent
                            anchors.margins: 5
                            wrapMode: Text.Wrap
                            font.pixelSize: theme.textSize - 2
                            color: theme.warning
                            text: {
                                const ex = (root.renpy.textbox && root.renpy.textbox.existing_settings) ? root.renpy.textbox.existing_settings : {}
                                const cats = ex.categories || []
                                return qsTr("Built-in textbox settings detected (%1). Editor starts as Game Default.").arg(cats.join(", "))
                            }
                        }
                    }
                }
            }

            // Ren'Py renderer override (Windows/Proton builds)
            RowLayout {
                Layout.fillWidth: true
                visible: root.runner === "proton"
                spacing: 10
                Label {
                    text: qsTr("Ren'Py Renderer")
                    font.pixelSize: theme.textSize - 1
                    color: theme.foreground
                }
                ComboBox {
                    Layout.preferredWidth: 210
                    implicitHeight: 30
                    topInset: 0
                    bottomInset: 0
                    font.pixelSize: theme.textSize - 1
                    Material.roundedScale: theme.radius
                    model: [
                        { value: "auto", label: qsTr("Auto (ANGLE2 / DXVK)") },
                        { value: "angle2", label: "ANGLE2 (Direct3D -> DXVK)" },
                        { value: "gl2", label: "GL2 (OpenGL)" }
                    ]
                    textRole: "label"
                    currentIndex: {
                        const v = (root.game && root.game.renpy_renderer) ? root.game.renpy_renderer : "auto"
                        return v === "angle2" ? 1 : (v === "gl2" ? 2 : 0)
                    }
                    onActivated: function(idx) {
                        const vals = ["auto", "angle2", "gl2"]
                        backend.updateField("renpy_renderer", vals[idx])
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }
    }

    // --- Proton / Windows Runtime ---
    Rectangle {
        Layout.fillWidth: true
        visible: root.runner === "proton"
        implicitHeight: protCol.implicitHeight + 20
        radius: theme.radius
        color: theme.surface
        border.width: 1
        border.color: theme.border

        ColumnLayout {
            id: protCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            Label {
                text: qsTr("Proton / Windows Runtime")
                font.pixelSize: theme.textSize
                font.bold: true
                color: theme.foreground
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Label {
                        text: qsTr("Wine New WoW64 (32-bit Shader Support)")
                        font.bold: true
                        font.pixelSize: theme.textSize - 1
                        color: theme.foreground
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Filters 32-bit D3D9/11 titles via 64-bit Vulkan.")
                        wrapMode: Text.Wrap
                        font.pixelSize: theme.textSize - 2
                        color: theme.muted
                    }
                }
                AppSwitch {
                    checked: !root.game || root.game.wow64 !== "0"
                    onToggled: function(val) { backend.updateField("wow64", val ? "1" : "0") }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Label {
                    text: qsTr("Wine Prefix")
                    font.pixelSize: theme.textSize - 1
                    color: theme.foreground
                }
                ComboBox {
                    Layout.preferredWidth: 190
                    implicitHeight: 30
                    topInset: 0
                    bottomInset: 0
                    font.pixelSize: theme.textSize - 1
                    Material.roundedScale: theme.radius
                    model: [qsTr("Shared (default)"), qsTr("Isolated per-game")]
                    currentIndex: (root.game && root.game.prefix_mode === "game") ? 1 : 0
                    onActivated: function(idx) {
                        backend.updateField("prefix_mode", idx === 1 ? "game" : "shared")
                    }
                }
                AppButton {
                    text: qsTr("Open Prefix")
                    onClicked: backend.openPrefixFolder()
                }
                Item { Layout.fillWidth: true }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Label {
                    text: qsTr("Game Locale")
                    font.pixelSize: theme.textSize - 1
                    color: theme.foreground
                }
                ComboBox {
                    Layout.preferredWidth: 200
                    implicitHeight: 30
                    topInset: 0
                    bottomInset: 0
                    font.pixelSize: theme.textSize - 1
                    Material.roundedScale: theme.radius
                    model: backend.locales
                    displayText: currentText === "" ? qsTr("System default") : currentText
                    delegate: ItemDelegate {
                        required property string modelData
                        width: parent ? parent.width : 200
                        implicitHeight: 28
                        font.pixelSize: theme.textSize - 1
                        text: modelData === "" ? qsTr("System default") : modelData
                    }
                    currentIndex: {
                        const cur = (root.game && root.game.lang) ? root.game.lang : ""
                        const idx = backend.locales.indexOf(cur)
                        return idx >= 0 ? idx : 0
                    }
                    onActivated: function(idx) {
                        backend.updateField("lang", backend.locales[idx])
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }
    }

    // --- Native Linux Runtime ---
    Rectangle {
        Layout.fillWidth: true
        visible: root.runner === "native"
        implicitHeight: natCol.implicitHeight + 20
        radius: theme.radius
        color: theme.surface
        border.width: 1
        border.color: theme.border

        ColumnLayout {
            id: natCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            Label {
                text: qsTr("Native Linux Runtime")
                font.pixelSize: theme.textSize
                font.bold: true
                color: theme.foreground
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Label {
                        text: qsTr("Translate OpenGL via Zink")
                        font.bold: true
                        font.pixelSize: theme.textSize - 1
                        color: theme.foreground
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Routes OpenGL titles onto Vulkan so vkBasalt can filter them.")
                        wrapMode: Text.Wrap
                        font.pixelSize: theme.textSize - 2
                        color: theme.muted
                    }
                }
                AppSwitch {
                    checked: !root.game || root.game.gl_mode !== "auto"
                    onToggled: function(val) { backend.updateField("gl_mode", val ? "zink" : "auto") }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Label {
                    text: qsTr("Game Locale")
                    font.pixelSize: theme.textSize - 1
                    color: theme.foreground
                }
                ComboBox {
                    Layout.preferredWidth: 200
                    implicitHeight: 30
                    topInset: 0
                    bottomInset: 0
                    font.pixelSize: theme.textSize - 1
                    Material.roundedScale: theme.radius
                    model: backend.locales
                    displayText: currentText === "" ? qsTr("System default") : currentText
                    delegate: ItemDelegate {
                        required property string modelData
                        width: parent ? parent.width : 200
                        implicitHeight: 28
                        font.pixelSize: theme.textSize - 1
                        text: modelData === "" ? qsTr("System default") : modelData
                    }
                    currentIndex: {
                        const cur = (root.game && root.game.lang) ? root.game.lang : ""
                        const idx = backend.locales.indexOf(cur)
                        return idx >= 0 ? idx : 0
                    }
                    onActivated: function(idx) {
                        backend.updateField("lang", backend.locales[idx])
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }
    }
}
