import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1060
    height: 700
    minimumWidth: 780
    minimumHeight: 500
    visible: true
    title: "Migaki"
    color: theme.background

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    // 0: Visuals, 1: Runner Tools, 2: System & Translation, 3: Logs
    property int activeTab: 0
    // Expanded family dropdown state (maps family key -> bool)
    property var openShaderFamilies: ({})
    property var openUpscaleFamilies: ({})

    function toggleShaderFamily(fam) {
        const next = Object.assign({}, openShaderFamilies)
        next[fam] = !next[fam]
        openShaderFamilies = next
    }

    function toggleUpscaleFamily(fam) {
        const next = Object.assign({}, openUpscaleFamilies)
        next[fam] = !next[fam]
        openUpscaleFamilies = next
    }

    readonly property bool textInputFocused: {
        const item = win.activeFocusItem
        return Boolean(item && (item instanceof TextInput || item instanceof TextEdit))
    }
    readonly property bool typing: dialogs.anyOpen || textInputFocused
    readonly property var curGame: backend.selectedGame
    readonly property bool hasSelection: Boolean(backend.selectedGid && curGame && curGame.gid)

    // Intercept WM close requests (e.g. Hyprland Mod+Q) when a submenu/dialog is open
    // so only the active dialog closes instead of terminating the whole launcher.
    onClosing: function(close) {
        if (dialogs.anyOpen) {
            close.accepted = false
            dialogs.closeActive()
        }
    }

    // Keyboard-first shortcuts (Omarchy standard)
    Shortcut { sequence: "?"; enabled: !win.textInputFocused; onActivated: dialogs.toggleHelp() }
    Shortcut { sequence: "Q"; enabled: !win.typing; onActivated: Qt.quit() }
    Shortcut { sequence: "N"; enabled: !win.typing; onActivated: dialogs.openAdd() }
    Shortcut { sequence: "D"; enabled: !win.typing; onActivated: dialogs.openDoctor() }
    Shortcut { sequence: ","; enabled: !win.typing; onActivated: dialogs.openSettings() }
    Shortcut { sequence: "/"; enabled: !win.typing; onActivated: searchField.forceActiveFocus() }
    Shortcut { sequence: "Up"; enabled: !win.typing; onActivated: backend.selectRelative(-1) }
    Shortcut { sequence: "Down"; enabled: !win.typing; onActivated: backend.selectRelative(1) }
    Shortcut { sequence: "1"; enabled: !win.typing; onActivated: win.activeTab = 0 }
    Shortcut { sequence: "2"; enabled: !win.typing; onActivated: win.activeTab = 1 }
    Shortcut { sequence: "3"; enabled: !win.typing; onActivated: win.activeTab = 2 }
    Shortcut { sequence: "4"; enabled: !win.typing; onActivated: win.activeTab = 3 }
    Shortcut {
        sequence: "Space"
        enabled: !win.typing && win.hasSelection
        onActivated: backend.running ? backend.stopGame() : backend.launchSelected("normal")
    }
    Shortcut {
        sequence: "U"
        enabled: !win.typing && win.hasSelection && !backend.running
        onActivated: backend.launchSelected("unfiltered")
    }

    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // =================================================================
            // Top Header Bar
            // =================================================================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                color: theme.surface

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 10

                    Image {
                        source: "qrc:/migaki.svg"
                        sourceSize.width: 26
                        sourceSize.height: 26
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                    }

                    Label {
                        text: "Migaki"
                        font.pixelSize: theme.textSize + 3
                        font.bold: true
                        color: theme.foreground
                    }

                    // Compact live status indicator
                    Rectangle {
                        Layout.leftMargin: 4
                        implicitWidth: statusRow.implicitWidth + 14
                        implicitHeight: 22
                        radius: Math.min(11, theme.radius > 0 ? 11 : 0)
                        color: backend.running
                               ? Qt.rgba(theme.success.r, theme.success.g, theme.success.b, 0.16)
                               : theme.background
                        border.width: 1
                        border.color: backend.running ? theme.success : theme.border

                        RowLayout {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                Layout.preferredWidth: 6
                                Layout.preferredHeight: 6
                                radius: 3
                                color: backend.running ? theme.success
                                       : (backend.bridgeUp ? theme.accent : theme.muted)
                            }
                            Label {
                                text: backend.statusText
                                font.pixelSize: Math.max(10, theme.textSize - 2)
                                color: backend.running ? theme.success : theme.muted
                                elide: Text.ElideRight
                                Layout.maximumWidth: 240
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    AppButton {
                        visible: Boolean(backend.rpgEditor && backend.rpgEditor.connected)
                        text: qsTr("Live Editor")
                        onClicked: dialogs.openLiveEditor()
                    }

                    AppButton {
                        objectName: "addGameButton"
                        primary: true
                        text: qsTr("+ Add Game")
                        onClicked: dialogs.openAdd()
                    }

                    AppButton {
                        ghost: true
                        text: qsTr("Doctor")
                        onClicked: dialogs.openDoctor()
                    }

                    AppButton {
                        ghost: true
                        text: qsTr("Settings")
                        onClicked: dialogs.openSettings()
                    }

                    AppButton {
                        ghost: true
                        text: "?"
                        onClicked: dialogs.toggleHelp()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: theme.border
            }

            // =================================================================
            // Master-Detail Split
            // =================================================================
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // --- Left Sidebar: Library ---
                Rectangle {
                    Layout.preferredWidth: 280
                    Layout.fillHeight: true
                    color: theme.surface

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        TextField {
                            id: searchField
                            objectName: "searchField"
                            Layout.fillWidth: true
                            implicitHeight: 36
                            topInset: 0
                            bottomInset: 0
                            topPadding: 6
                            bottomPadding: 6
                            font.pixelSize: theme.textSize
                            placeholderText: qsTr("Search library… (/)")
                            text: backend.searchQuery
                            onTextEdited: backend.searchQuery = text
                            Keys.onEscapePressed: {
                                backend.searchQuery = ""
                                searchField.focus = false
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ListView {
                                id: gameList
                                objectName: "gameList"
                                anchors.fill: parent
                                clip: true
                                spacing: 0
                                cacheBuffer: 240
                                model: backend.games

                                contentWidth: width - gameListSb.gutter
                                ScrollBar.vertical: AppScrollBar { id: gameListSb }

                                delegate: Item {
                                    id: rowDelegate
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSelected: modelData.gid === backend.selectedGid

                                    width: ListView.view.width - gameListSb.gutter
                                    height: 60

                                    HoverHandler {
                                        id: rowHover
                                        cursorShape: Qt.PointingHandCursor
                                    }
                                    TapHandler {
                                        onTapped: backend.selectGame(rowDelegate.modelData.gid)
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.topMargin: 2
                                        anchors.bottomMargin: 2
                                        radius: Math.min(4, theme.radius)
                                        color: rowDelegate.isSelected
                                               ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, theme.light ? 0.14 : 0.16)
                                               : (rowHover.hovered ? theme.surfaceRaised : "transparent")
                                        border.width: rowDelegate.isSelected ? 1 : 0
                                        border.color: rowDelegate.isSelected ? theme.accent : "transparent"

                                        Rectangle {
                                            visible: rowDelegate.isSelected
                                            width: 3
                                            height: parent.height - 12
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.leftMargin: 2
                                            radius: Math.min(2, theme.radius)
                                            color: theme.accent
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            spacing: 8

                                            Rectangle {
                                                Layout.preferredWidth: 28
                                                Layout.preferredHeight: 28
                                                radius: Math.min(4, theme.radius)
                                                color: theme.background
                                                border.width: 1
                                                border.color: theme.border

                                                Image {
                                                    anchors.fill: parent
                                                    anchors.margins: 2
                                                    source: rowDelegate.modelData.icon || ""
                                                    sourceSize.width: 56
                                                    sourceSize.height: 56
                                                    asynchronous: true
                                                    cache: true
                                                    fillMode: Image.PreserveAspectFit
                                                    visible: status === Image.Ready
                                                }
                                                Label {
                                                    anchors.centerIn: parent
                                                    visible: !rowDelegate.modelData.icon
                                                    text: (rowDelegate.modelData.name || "M").substring(0, 1).toUpperCase()
                                                    font.bold: true
                                                    font.pixelSize: theme.textSize
                                                    color: theme.accent
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1

                                                Label {
                                                    Layout.fillWidth: true
                                                    text: rowDelegate.modelData.name || ""
                                                    elide: Text.ElideRight
                                                    font.pixelSize: theme.textSize - 1
                                                    font.weight: rowDelegate.isSelected ? Font.DemiBold : Font.Normal
                                                    color: theme.foreground
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 5

                                                    Label {
                                                        text: rowDelegate.modelData.runnerLabel || ""
                                                        font.pixelSize: Math.max(10, theme.textSize - 3)
                                                        color: theme.muted
                                                    }

                                                    Label {
                                                        text: "·"
                                                        font.pixelSize: Math.max(10, theme.textSize - 3)
                                                        color: theme.muted
                                                    }

                                                    Label {
                                                        Layout.fillWidth: true
                                                        text: rowDelegate.modelData.modeTag || ""
                                                        elide: Text.ElideRight
                                                        font.pixelSize: Math.max(10, theme.textSize - 3)
                                                        color: rowDelegate.modelData.upscaleOn
                                                               ? theme.colors.cyan
                                                               : (rowDelegate.modelData.shadersOn ? theme.accent : theme.muted)
                                                    }

                                                    Rectangle {
                                                        visible: Boolean(rowDelegate.modelData.running)
                                                        Layout.preferredWidth: 7
                                                        Layout.preferredHeight: 7
                                                        radius: 4
                                                        color: theme.success
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Label {
                                anchors.centerIn: parent
                                width: parent.width - 16
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                visible: gameList.count === 0
                                text: backend.totalGameCount === 0
                                      ? qsTr("Press N to add a game")
                                      : qsTr("No games match \"%1\".").arg(backend.searchQuery)
                                color: theme.muted
                                font.pixelSize: theme.textSize - 2
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: theme.border
                        }

                        Label {
                            Layout.fillWidth: true
                            text: qsTr("%Ln game(s) · N Add · Space Play", "", backend.totalGameCount)
                            font.pixelSize: Math.max(10, theme.textSize - 3)
                            color: theme.muted
                            elide: Text.ElideRight
                        }
                    }
                }

                // Vertical divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: theme.border
                }

                // --- Right Pane: Detail Workspace ---
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // Minimal empty state (no filler paragraphs)
                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: !win.hasSelection
                        spacing: 12

                        Image {
                            Layout.alignment: Qt.AlignHCenter
                            source: "qrc:/migaki.svg"
                            sourceSize.width: 44
                            sourceSize.height: 44
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 44
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Migaki"
                            font.pixelSize: theme.textSize + 5
                            font.bold: true
                            color: theme.foreground
                        }
                        AppButton {
                            Layout.alignment: Qt.AlignHCenter
                            primary: true
                            text: qsTr("+ Add Game")
                            onClicked: dialogs.openAdd()
                        }
                    }

                    // Active Game Workspace
                    ColumnLayout {
                        anchors.fill: parent
                        visible: win.hasSelection
                        spacing: 0

                        // --- Compact Game Hero Header ---
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: heroRow.implicitHeight + 18
                            color: theme.background

                            RowLayout {
                                id: heroRow
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                anchors.topMargin: 10
                                anchors.bottomMargin: 8
                                spacing: 10

                                Rectangle {
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    radius: Math.min(5, theme.radius)
                                    color: theme.surface
                                    border.width: 1
                                    border.color: theme.border

                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        source: win.curGame.icon || ""
                                        sourceSize.width: 72
                                        sourceSize.height: 72
                                        asynchronous: true
                                        cache: true
                                        fillMode: Image.PreserveAspectFit
                                        visible: status === Image.Ready
                                    }
                                    Label {
                                        anchors.centerIn: parent
                                        visible: !win.curGame.icon
                                        text: (win.curGame.name || "M").substring(0, 1).toUpperCase()
                                        font.bold: true
                                        font.pixelSize: theme.textSize + 4
                                        color: theme.accent
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Label {
                                            text: win.curGame.name || ""
                                            font.pixelSize: theme.textSize + 4
                                            font.bold: true
                                            color: theme.foreground
                                            elide: Text.ElideRight
                                            Layout.maximumWidth: 360
                                        }
                                        Rectangle {
                                            visible: Boolean(backend.selectedTools && backend.selectedTools.detect && backend.selectedTools.detect.detail)
                                            implicitWidth: engLbl.implicitWidth + 10
                                            implicitHeight: 18
                                            radius: Math.min(3, theme.radius)
                                            color: theme.surfaceRaised
                                            border.width: 1
                                            border.color: theme.border
                                            Label {
                                                id: engLbl
                                                anchors.centerIn: parent
                                                text: (backend.selectedTools && backend.selectedTools.detect)
                                                      ? (backend.selectedTools.detect.detail || "")
                                                      : ""
                                                font.pixelSize: Math.max(9, theme.textSize - 3)
                                                color: theme.muted
                                            }
                                        }
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: win.curGame.path || ""
                                        elide: Text.ElideMiddle
                                        font.pixelSize: theme.textSize - 2
                                        color: theme.muted
                                    }
                                }

                                // Slim Action Buttons (28px)
                                RowLayout {
                                    spacing: 5

                                    AppButton {
                                        objectName: "playButton"
                                        primary: !backend.running
                                        danger: backend.running
                                        text: backend.running ? qsTr("Stop") : qsTr("Play")
                                        onClicked: backend.running ? backend.stopGame() : backend.launchSelected("normal")
                                    }

                                    AppButton {
                                        visible: Boolean(win.curGame.translate && win.curGame.translate.enabled === "1")
                                        enabled: !backend.running
                                        text: qsTr("Translate")
                                        onClicked: backend.launchSelected("translate")
                                    }

                                    AppButton {
                                        enabled: !backend.running
                                        text: qsTr("A/B")
                                        tooltip: qsTr("Launch unfiltered baseline")
                                        onClicked: backend.launchSelected("unfiltered")
                                    }

                                    AppButton {
                                        text: qsTr("Folder")
                                        onClicked: backend.openGameFolder()
                                    }

                                    AppButton {
                                        text: qsTr("Remove")
                                        onClicked: dialogs.openDeleteConfirm()
                                    }
                                }
                            }
                        }

                        // --- Slim Section Tabs (26px) ---
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 18
                            Layout.rightMargin: 18
                            Layout.bottomMargin: 8
                            spacing: 5

                            Repeater {
                                model: [
                                    { idx: 0, title: qsTr("Shaders & Upscale") },
                                    { idx: 1, title: qsTr("Runner Tools") },
                                    { idx: 2, title: qsTr("System & Translation") },
                                    { idx: 3, title: qsTr("Logs & Command") }
                                ]
                                Rectangle {
                                    required property var modelData
                                    readonly property bool active: win.activeTab === modelData.idx
                                    implicitWidth: tabLbl.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: Math.min(4, theme.radius)
                                    color: active
                                           ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, theme.light ? 0.16 : 0.18)
                                           : (tabHover.hovered ? theme.surface : "transparent")
                                    border.width: 1
                                    border.color: active ? theme.accent : theme.border

                                    HoverHandler {
                                        id: tabHover
                                        cursorShape: Qt.PointingHandCursor
                                    }
                                    TapHandler { onTapped: win.activeTab = modelData.idx }

                                    Label {
                                        id: tabLbl
                                        anchors.centerIn: parent
                                        text: modelData.title
                                        font.pixelSize: theme.textSize - 2
                                        font.bold: active
                                        color: active ? theme.accent : theme.foreground
                                    }
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: theme.border
                        }

                        // --- Tab Pages ---
                        StackLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            currentIndex: win.activeTab

                            // =================================================
                            // TAB 0: Visuals & Upscaling (Split Shaders | Upscale)
                            // =================================================
                            Item {
                                id: visTab
                                readonly property bool shadersOn: win.curGame.shaders !== "0"
                                readonly property bool upscaleOn: win.curGame.upscale === "1"
                                readonly property var upProf: win.curGame.upscale_profile || ({})

                                function groupByFamily(list) {
                                    const order = []
                                    const byFam = {}
                                    const arr = list || []
                                    for (let i = 0; i < arr.length; ++i) {
                                        const item = arr[i]
                                        const fam = (item && item.family) ? String(item.family) : "other"
                                        if (!byFam[fam]) {
                                            byFam[fam] = []
                                            order.push(fam)
                                        }
                                        byFam[fam].push(item)
                                    }
                                    const out = []
                                    for (let j = 0; j < order.length; ++j) {
                                        out.push({ family: order[j], items: byFam[order[j]] })
                                    }
                                    return out
                                }

                                function prettyFamilyKey(fam) {
                                    const s = String(fam || "").replace(/[_-]+/g, " ").trim()
                                    return s ? (s.charAt(0).toUpperCase() + s.slice(1)) : qsTr("Other")
                                }

                                function shaderFamilyLabel(fam) {
                                    void translator.language
                                    switch (fam) {
                                    case "cnn": return qsTr("Anime4K Restore")
                                    case "soft": return qsTr("Anime4K Restore Soft")
                                    case "clear": return qsTr("3D")
                                    default: return prettyFamilyKey(fam)
                                    }
                                }

                                function upscaleFamilyLabel(fam) {
                                    void translator.language
                                    switch (fam) {
                                    case "cunny": return "CuNNy"
                                    case "anime4k": return "Anime4K"
                                    case "spatial": return qsTr("Spatial")
                                    case "classic": return qsTr("Classic")
                                    default: return prettyFamilyKey(fam)
                                    }
                                }

                                function localizedUpscaleOption(val, fallback) {
                                    void translator.language
                                    switch (val) {
                                    case "cunny-4x12": return qsTr("4x12-NVL (Light)")
                                    case "cunny": return qsTr("4x16-NVL (Balanced)")
                                    case "cunny-4x24": return qsTr("4x24-NVL (Sharp)")
                                    case "cunny-8x32": return qsTr("8x32-NVL (Ultra)")
                                    case "anime4k": return "CNN UL"
                                    case "linear": return qsTr("Bilinear")
                                    case "nearest": return qsTr("Nearest Neighbor")
                                    case "pixel": return qsTr("Pixel (Integer)")
                                    default: return fallback || val
                                    }
                                }

                                function shortUpscaleBadge(val, fallback) {
                                    void translator.language
                                    switch (val) {
                                    case "cunny-4x12": return "4x12"
                                    case "cunny": return "4x16"
                                    case "cunny-4x24": return "4x24"
                                    case "cunny-8x32": return "8x32"
                                    case "anime4k": return "CNN UL"
                                    case "fsr": return "FSR 1.0"
                                    case "nis": return "NIS"
                                    case "pixel": return qsTr("Pixel")
                                    case "linear": return qsTr("Bilinear")
                                    case "nearest": return qsTr("Nearest")
                                    default: return fallback || val
                                    }
                                }

                                readonly property var shaderGroups: groupByFamily(backend.variants)
                                readonly property var upscaleGroups: groupByFamily(backend.upscaleFilters)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 10

                                    // --- Split Row: Shaders (left) | Upscale (right) ---
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        spacing: 10

                                        // LEFT HALF: Shaders
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.preferredWidth: visTab.shadersOn
                                                                   ? (visTab.upscaleOn ? 52 : 70)
                                                                   : (visTab.upscaleOn ? 30 : 50)
                                            radius: theme.radius
                                            color: theme.surface
                                            border.width: 1
                                            border.color: visTab.shadersOn ? theme.accent : theme.border

                                            Behavior on border.color { ColorAnimation { duration: 65 } }

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: 8

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8
                                                    Label {
                                                        text: qsTr("Shaders")
                                                        font.pixelSize: theme.textSize
                                                        font.bold: true
                                                        color: theme.foreground
                                                        Layout.fillWidth: true
                                                    }
                                                    AppSwitch {
                                                        objectName: "shadersSwitch"
                                                        checked: win.curGame.shaders !== "0"
                                                        onToggled: function(val) {
                                                            backend.updateField("shaders", val ? "1" : "0")
                                                        }
                                                    }
                                                }

                                                // Scrollable shader family dropdowns (when On)
                                                Flickable {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    visible: win.curGame.shaders !== "0"
                                                    contentWidth: width - shaderSb.gutter
                                                    contentHeight: variantCol.implicitHeight + 4
                                                    clip: true
                                                    boundsBehavior: Flickable.StopAtBounds
                                                    ScrollBar.vertical: AppScrollBar { id: shaderSb }

                                                    ColumnLayout {
                                                        id: variantCol
                                                        width: parent.width
                                                        spacing: 6

                                                        Repeater {
                                                            model: visTab.shaderGroups

                                                            Rectangle {
                                                                id: shaderFamilyBox
                                                                required property var modelData
                                                                readonly property string famKey: modelData.family || ""
                                                                readonly property var famItems: modelData.items || []
                                                                readonly property bool isOpen: Boolean(win.openShaderFamilies[famKey])
                                                                readonly property string activeVariant: win.curGame.variant || "L"
                                                                readonly property bool containsActive: {
                                                                    for (let i = 0; i < famItems.length; ++i) {
                                                                        if (famItems[i].id === activeVariant)
                                                                            return true
                                                                    }
                                                                    return false
                                                                }

                                                                Layout.fillWidth: true
                                                                implicitHeight: sfCol.implicitHeight
                                                                radius: Math.min(5, theme.radius)
                                                                color: theme.background
                                                                border.width: 1
                                                                border.color: containsActive ? theme.accent : theme.border

                                                                ColumnLayout {
                                                                    id: sfCol
                                                                    width: parent.width
                                                                    spacing: 0

                                                                    Rectangle {
                                                                        Layout.fillWidth: true
                                                                        implicitHeight: 36
                                                                        radius: Math.min(4, theme.radius)
                                                                        color: sfHeaderHover.hovered
                                                                               ? theme.surfaceRaised
                                                                               : "transparent"

                                                                        HoverHandler {
                                                                            id: sfHeaderHover
                                                                            cursorShape: Qt.PointingHandCursor
                                                                        }
                                                                        TapHandler {
                                                                            onTapped: win.toggleShaderFamily(shaderFamilyBox.famKey)
                                                                        }

                                                                        RowLayout {
                                                                            anchors.fill: parent
                                                                            anchors.leftMargin: 10
                                                                            anchors.rightMargin: 10
                                                                            spacing: 8

                                                                            Label {
                                                                                text: shaderFamilyBox.isOpen ? "▾" : "▸"
                                                                                font.pixelSize: theme.textSize - 1
                                                                                color: shaderFamilyBox.containsActive ? theme.accent : theme.muted
                                                                            }

                                                                            Label {
                                                                                text: visTab.shaderFamilyLabel(shaderFamilyBox.famKey)
                                                                                font.pixelSize: theme.textSize - 1
                                                                                font.bold: true
                                                                                color: theme.foreground
                                                                            }

                                                                            Rectangle {
                                                                                visible: shaderFamilyBox.containsActive
                                                                                implicitWidth: sfActiveLbl.implicitWidth + 10
                                                                                implicitHeight: 19
                                                                                radius: Math.min(3, theme.radius)
                                                                                color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.18)
                                                                                Label {
                                                                                    id: sfActiveLbl
                                                                                    anchors.centerIn: parent
                                                                                    text: shaderFamilyBox.activeVariant.replace(/_/g, " ")
                                                                                    font.pixelSize: Math.max(9, theme.textSize - 3)
                                                                                    font.bold: true
                                                                                    color: theme.accent
                                                                                }
                                                                            }

                                                                            Item { Layout.fillWidth: true }

                                                                            Label {
                                                                                text: String(shaderFamilyBox.famItems.length)
                                                                                font.pixelSize: theme.textSize - 2
                                                                                color: theme.muted
                                                                            }
                                                                        }
                                                                    }

                                                                    ColumnLayout {
                                                                        Layout.fillWidth: true
                                                                        Layout.leftMargin: 8
                                                                        Layout.rightMargin: 8
                                                                        Layout.topMargin: 2
                                                                        Layout.bottomMargin: 8
                                                                        visible: shaderFamilyBox.isOpen
                                                                        spacing: 6

                                                                        Repeater {
                                                                            model: shaderFamilyBox.isOpen ? shaderFamilyBox.famItems : []
                                                                            VariantCard {
                                                                                required property var modelData
                                                                                Layout.fillWidth: true
                                                                                variantId: modelData.id || ""
                                                                                badge: modelData.badge || "CNN"
                                                                                tier: modelData.tier || ""
                                                                                resolution: modelData.res || ""
                                                                                cost: modelData.cost || 1
                                                                                note: modelData.note || ""
                                                                                selected: (win.curGame.variant || "L") === modelData.id
                                                                                onClicked: backend.updateField("variant", modelData.id)
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }

                                                // Compact off placeholder
                                                Item {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    visible: win.curGame.shaders === "0"
                                                    Label {
                                                        anchors.centerIn: parent
                                                        text: qsTr("Disabled")
                                                        font.pixelSize: theme.textSize - 1
                                                        color: theme.muted
                                                    }
                                                }
                                            }
                                        }

                                        // RIGHT HALF: Upscale
                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.preferredWidth: visTab.upscaleOn
                                                                   ? (visTab.shadersOn ? 48 : 70)
                                                                   : (visTab.shadersOn ? 30 : 50)
                                            radius: theme.radius
                                            color: theme.surface
                                            border.width: 1
                                            border.color: visTab.upscaleOn ? theme.accent : theme.border

                                            Behavior on border.color { ColorAnimation { duration: 65 } }

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 12
                                                spacing: 10

                                                readonly property var prof: win.curGame.upscale_profile || ({})

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8
                                                    Label {
                                                        text: qsTr("Upscale")
                                                        font.pixelSize: theme.textSize
                                                        font.bold: true
                                                        color: theme.foreground
                                                        Layout.fillWidth: true
                                                    }
                                                    AppSwitch {
                                                        objectName: "upscaleSwitch"
                                                        checked: win.curGame.upscale === "1"
                                                        onToggled: function(val) {
                                                            backend.updateField("upscale", val ? "1" : "0")
                                                        }
                                                    }
                                                }

                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    visible: !backend.gamescopeInstalled
                                                    implicitHeight: gsWarn.implicitHeight + 10
                                                    radius: Math.min(4, theme.radius)
                                                    color: Qt.rgba(theme.warning.r, theme.warning.g, theme.warning.b, 0.14)
                                                    border.width: 1
                                                    border.color: theme.warning
                                                    Label {
                                                        id: gsWarn
                                                        anchors.fill: parent
                                                        anchors.margins: 5
                                                        wrapMode: Text.Wrap
                                                        color: theme.warning
                                                        font.pixelSize: theme.textSize - 2
                                                        text: qsTr("Upscaler runtime not installed. Run ./install.sh.")
                                                    }
                                                }

                                                // Upscale controls (revealed when Upscale is On)
                                                Flickable {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    visible: win.curGame.upscale === "1"
                                                    contentWidth: width - upSb.gutter
                                                    contentHeight: upOptCol.implicitHeight + 4
                                                    clip: true
                                                    boundsBehavior: Flickable.StopAtBounds
                                                    ScrollBar.vertical: AppScrollBar { id: upSb }

                                                    ColumnLayout {
                                                        id: upOptCol
                                                        width: parent.width
                                                        spacing: 10

                                                        readonly property var prof: win.curGame.upscale_profile || ({})
                                                        readonly property string activeFilter: prof.filter || "cunny"

                                                        function localizedVerdict(v) {
                                                            void translator.language
                                                            switch (v) {
                                                            case "exact": return qsTr("EXACT")
                                                            case "downscale": return qsTr("DOWNSCALE")
                                                            case "upscale": return qsTr("UPSCALE")
                                                            default: return qsTr("DISABLED")
                                                            }
                                                        }

                                                        function localizedUpscaleNote(note) {
                                                            void translator.language
                                                            if (!note) return ""
                                                            if (note === "Launch once with upscale enabled to measure."
                                                                || note === "Launch once with 2x upscale enabled to measure."
                                                                || note === "not measured yet: launch once with 2x upscale enabled"
                                                                || note === "not measured yet: launch once with upscale enabled")
                                                                return qsTr("Launch once with upscale enabled to measure.")
                                                            const m = note.match(/^(?:2x lands exactly on|Output matches) (.+)$/)
                                                            if (m) return qsTr("Output matches %1").arg(m[1])
                                                            return note.replace(/\b2x\s+/gi, "")
                                                        }

                                                        // Upscaler family dropdowns
                                                        ColumnLayout {
                                                            Layout.fillWidth: true
                                                            spacing: 6

                                                            Repeater {
                                                                model: visTab.upscaleGroups

                                                                Rectangle {
                                                                    id: upFamilyBox
                                                                    required property var modelData
                                                                    readonly property string famKey: modelData.family || ""
                                                                    readonly property var famItems: modelData.items || []
                                                                    readonly property bool isOpen: Boolean(win.openUpscaleFamilies[famKey])
                                                                    readonly property var activeItem: {
                                                                        for (let i = 0; i < famItems.length; ++i) {
                                                                            if (famItems[i].value === upOptCol.activeFilter)
                                                                                return famItems[i]
                                                                        }
                                                                        return null
                                                                    }
                                                                    readonly property bool containsActive: Boolean(activeItem)

                                                                    Layout.fillWidth: true
                                                                    implicitHeight: ufCol.implicitHeight
                                                                    radius: Math.min(5, theme.radius)
                                                                    color: theme.background
                                                                    border.width: 1
                                                                    border.color: containsActive ? theme.accent : theme.border

                                                                    ColumnLayout {
                                                                        id: ufCol
                                                                        width: parent.width
                                                                        spacing: 0

                                                                        Rectangle {
                                                                            Layout.fillWidth: true
                                                                            implicitHeight: 36
                                                                            radius: Math.min(4, theme.radius)
                                                                            color: ufHeaderHover.hovered
                                                                                   ? theme.surfaceRaised
                                                                                   : "transparent"

                                                                            HoverHandler {
                                                                                id: ufHeaderHover
                                                                                cursorShape: Qt.PointingHandCursor
                                                                            }
                                                                            TapHandler {
                                                                                onTapped: win.toggleUpscaleFamily(upFamilyBox.famKey)
                                                                            }

                                                                            RowLayout {
                                                                                anchors.fill: parent
                                                                                anchors.leftMargin: 10
                                                                                anchors.rightMargin: 10
                                                                                spacing: 8

                                                                                Label {
                                                                                    text: upFamilyBox.isOpen ? "▾" : "▸"
                                                                                    font.pixelSize: theme.textSize - 1
                                                                                    color: upFamilyBox.containsActive ? theme.accent : theme.muted
                                                                                }

                                                                                Label {
                                                                                    text: visTab.upscaleFamilyLabel(upFamilyBox.famKey)
                                                                                    font.pixelSize: theme.textSize - 1
                                                                                    font.bold: true
                                                                                    color: theme.foreground
                                                                                }

                                                                                Rectangle {
                                                                                    visible: upFamilyBox.containsActive
                                                                                    implicitWidth: ufActiveLbl.implicitWidth + 10
                                                                                    implicitHeight: 19
                                                                                    radius: Math.min(3, theme.radius)
                                                                                    color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.18)
                                                                                    Label {
                                                                                        id: ufActiveLbl
                                                                                        anchors.centerIn: parent
                                                                                        text: upFamilyBox.activeItem
                                                                                              ? visTab.shortUpscaleBadge(upFamilyBox.activeItem.value, upFamilyBox.activeItem.label)
                                                                                              : ""
                                                                                        font.pixelSize: Math.max(9, theme.textSize - 3)
                                                                                        font.bold: true
                                                                                        color: theme.accent
                                                                                    }
                                                                                }

                                                                                Item { Layout.fillWidth: true }

                                                                                Label {
                                                                                    text: String(upFamilyBox.famItems.length)
                                                                                    font.pixelSize: theme.textSize - 2
                                                                                    color: theme.muted
                                                                                }
                                                                            }
                                                                        }

                                                                        ColumnLayout {
                                                                            Layout.fillWidth: true
                                                                            Layout.leftMargin: 8
                                                                            Layout.rightMargin: 8
                                                                            Layout.topMargin: 2
                                                                            Layout.bottomMargin: 8
                                                                            visible: upFamilyBox.isOpen
                                                                            spacing: 5

                                                                            Repeater {
                                                                                model: upFamilyBox.isOpen ? upFamilyBox.famItems : []

                                                                                Rectangle {
                                                                                    required property var modelData
                                                                                    readonly property bool sel: upOptCol.activeFilter === modelData.value

                                                                                    Layout.fillWidth: true
                                                                                    implicitHeight: 32
                                                                                    radius: Math.min(4, theme.radius)
                                                                                    color: sel
                                                                                           ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, theme.light ? 0.14 : 0.16)
                                                                                           : (upOptHover.hovered ? theme.surfaceRaised : theme.surface)
                                                                                    border.width: sel ? 1.5 : 1
                                                                                    border.color: sel ? theme.accent : theme.border

                                                                                    HoverHandler {
                                                                                        id: upOptHover
                                                                                        cursorShape: Qt.PointingHandCursor
                                                                                    }
                                                                                    TapHandler {
                                                                                        onTapped: backend.updateUpscaleFilter(modelData.value)
                                                                                    }

                                                                                    RowLayout {
                                                                                        anchors.fill: parent
                                                                                        anchors.leftMargin: 10
                                                                                        anchors.rightMargin: 10
                                                                                        spacing: 8

                                                                                        Rectangle {
                                                                                            Layout.preferredWidth: 7
                                                                                            Layout.preferredHeight: 7
                                                                                            radius: 4
                                                                                            color: sel ? theme.accent : "transparent"
                                                                                            border.width: 1
                                                                                            border.color: sel ? theme.accent : theme.muted
                                                                                        }

                                                                                        Label {
                                                                                            Layout.fillWidth: true
                                                                                            text: visTab.localizedUpscaleOption(modelData.value, modelData.label)
                                                                                            font.pixelSize: theme.textSize - 1
                                                                                            font.bold: sel
                                                                                            color: theme.foreground
                                                                                            elide: Text.ElideRight
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }

                                                        ColumnLayout {
                                                            Layout.fillWidth: true
                                                            spacing: 4
                                                            Label {
                                                                text: qsTr("Render Resolution")
                                                                font.bold: true
                                                                font.pixelSize: theme.textSize - 1
                                                                color: theme.foreground
                                                            }
                                                            RowLayout {
                                                                Layout.fillWidth: true
                                                                spacing: 6
                                                                TextField {
                                                                    id: renderField
                                                                    Layout.fillWidth: true
                                                                    implicitHeight: 34
                                                                    topInset: 0
                                                                    bottomInset: 0
                                                                    topPadding: 5
                                                                    bottomPadding: 5
                                                                    font.pixelSize: theme.textSize - 1
                                                                    placeholderText: upOptCol.prof.render || "960x540"
                                                                    text: upOptCol.prof.render_set ? (upOptCol.prof.render || "") : ""
                                                                    onEditingFinished: backend.updateUpscaleRender(text)
                                                                }
                                                                AppButton {
                                                                    text: qsTr("Auto")
                                                                    enabled: Boolean(upOptCol.prof.render_set)
                                                                    onClicked: {
                                                                        renderField.text = ""
                                                                        backend.updateUpscaleRender("")
                                                                    }
                                                                }
                                                            }
                                                            Label {
                                                                Layout.fillWidth: true
                                                                wrapMode: Text.Wrap
                                                                font.pixelSize: theme.textSize - 2
                                                                color: theme.muted
                                                                text: {
                                                                    const r = upOptCol.prof.render || "960x540"
                                                                    const o = upOptCol.prof.output || "1920x1080"
                                                                    const src = upOptCol.prof.render_source || "auto"
                                                                    if (src === "manual")
                                                                        return qsTr("Manual: %1 -> Output %2").arg(r).arg(o)
                                                                    if (src === "engine")
                                                                        return qsTr("Auto (engine): %1 -> Output %2").arg(r).arg(o)
                                                                    return qsTr("Auto (½ monitor): %1 -> Output %2").arg(r).arg(o)
                                                                }
                                                            }
                                                        }

                                                        Rectangle {
                                                            Layout.fillWidth: true
                                                            implicitHeight: obsCol.implicitHeight + 14
                                                            radius: Math.min(4, theme.radius)
                                                            color: theme.background
                                                            border.width: 1
                                                            border.color: theme.border

                                                            ColumnLayout {
                                                                id: obsCol
                                                                anchors.fill: parent
                                                                anchors.margins: 7
                                                                spacing: 4
                                                                RowLayout {
                                                                    Layout.fillWidth: true
                                                                    spacing: 6
                                                                    Label {
                                                                        text: qsTr("Verdict:")
                                                                        font.bold: true
                                                                        font.pixelSize: theme.textSize - 2
                                                                        color: theme.muted
                                                                    }
                                                                    Label {
                                                                        text: upOptCol.localizedVerdict(upOptCol.prof.verdict || "disabled")
                                                                        font.bold: true
                                                                        font.pixelSize: theme.textSize - 2
                                                                        color: upOptCol.prof.verdict === "exact" ? theme.success
                                                                               : (upOptCol.prof.verdict === "disabled" ? theme.muted : theme.warning)
                                                                    }
                                                                    Item { Layout.fillWidth: true }
                                                                }
                                                                Label {
                                                                    Layout.fillWidth: true
                                                                    visible: Boolean(upOptCol.prof.observed_input)
                                                                    text: qsTr("Input %1 -> Scaled %2 -> Output %3")
                                                                              .arg(upOptCol.prof.observed_input || "-")
                                                                              .arg(upOptCol.prof.observed_cnn || "-")
                                                                              .arg(upOptCol.prof.output || "-")
                                                                    wrapMode: Text.Wrap
                                                                    font.pixelSize: theme.textSize - 2
                                                                    color: theme.foreground
                                                                }
                                                                Label {
                                                                    Layout.fillWidth: true
                                                                    text: upOptCol.localizedUpscaleNote(upOptCol.prof.note || "")
                                                                    wrapMode: Text.Wrap
                                                                    font.pixelSize: theme.textSize - 2
                                                                    color: theme.muted
                                                                }
                                                            }
                                                        }
                                                    }
                                                }

                                                // Compact off placeholder
                                                Item {
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    visible: win.curGame.upscale !== "1"
                                                    Label {
                                                        anchors.centerIn: parent
                                                        text: qsTr("Disabled")
                                                        font.pixelSize: theme.textSize - 1
                                                        color: theme.muted
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // --- Frame Cap (Off by default) & Overlay ---
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: perfRow.implicitHeight + 16
                                        radius: theme.radius
                                        color: theme.surface
                                        border.width: 1
                                        border.color: theme.border

                                        RowLayout {
                                            id: perfRow
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            anchors.topMargin: 8
                                            anchors.bottomMargin: 8
                                            spacing: 6

                                            readonly property var fpsPresets: ["off", "vsync", "30", "60", "90", "120", "144"]
                                            readonly property string curFps: win.curGame.fps || "off"
                                            readonly property bool isCustomFps: fpsPresets.indexOf(curFps) === -1
                                            property bool customFpsEditing: false

                                            Connections {
                                                target: backend
                                                function onSelectedGidChanged() {
                                                    perfRow.customFpsEditing = false
                                                }
                                            }

                                            function commitCustomFps() {
                                                const raw = customFpsField.text.trim()
                                                const n = parseInt(raw, 10)
                                                if (!isNaN(n) && n >= 1 && n <= 999 && String(n) === raw) {
                                                    perfRow.customFpsEditing = false
                                                    if (perfRow.curFps !== String(n))
                                                        backend.updateField("fps", String(n))
                                                } else if (perfRow.isCustomFps) {
                                                    customFpsField.text = perfRow.curFps
                                                    perfRow.customFpsEditing = false
                                                } else {
                                                    customFpsField.text = ""
                                                    perfRow.customFpsEditing = false
                                                }
                                            }

                                            Label {
                                                text: qsTr("FPS Cap")
                                                font.bold: true
                                                font.pixelSize: theme.textSize - 1
                                                color: theme.foreground
                                            }

                                            Repeater {
                                                model: perfRow.fpsPresets
                                                Rectangle {
                                                    required property string modelData
                                                    readonly property bool sel: !perfRow.customFpsEditing && perfRow.curFps === modelData
                                                    implicitWidth: fpsLbl.implicitWidth + 12
                                                    implicitHeight: 24
                                                    radius: Math.min(3, theme.radius)
                                                    color: sel ? theme.accent : theme.background
                                                    border.width: 1
                                                    border.color: sel ? theme.accent : theme.border
                                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                                    TapHandler {
                                                        onTapped: {
                                                            perfRow.customFpsEditing = false
                                                            backend.updateField("fps", modelData)
                                                        }
                                                    }
                                                    Label {
                                                        id: fpsLbl
                                                        anchors.centerIn: parent
                                                        text: modelData === "off"
                                                              ? qsTr("Off")
                                                              : (modelData === "vsync" ? qsTr("VSync") : modelData)
                                                        font.pixelSize: theme.textSize - 2
                                                        font.bold: sel
                                                        color: sel ? theme.accentForeground : theme.foreground
                                                    }
                                                }
                                            }

                                            // Custom FPS pill + inline numeric field
                                            Rectangle {
                                                id: customFpsPill
                                                readonly property bool sel: perfRow.isCustomFps || perfRow.customFpsEditing
                                                implicitWidth: customFpsLbl.implicitWidth + 12
                                                implicitHeight: 24
                                                radius: Math.min(3, theme.radius)
                                                color: sel ? theme.accent : theme.background
                                                border.width: 1
                                                border.color: sel ? theme.accent : theme.border
                                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                                TapHandler {
                                                    onTapped: {
                                                        perfRow.customFpsEditing = true
                                                        if (perfRow.isCustomFps)
                                                            customFpsField.text = perfRow.curFps
                                                        Qt.callLater(function() {
                                                            customFpsField.forceActiveFocus()
                                                            customFpsField.selectAll()
                                                        })
                                                    }
                                                }
                                                Label {
                                                    id: customFpsLbl
                                                    anchors.centerIn: parent
                                                    text: qsTr("Custom")
                                                    font.pixelSize: theme.textSize - 2
                                                    font.bold: customFpsPill.sel
                                                    color: customFpsPill.sel ? theme.accentForeground : theme.foreground
                                                }
                                            }

                                            Rectangle {
                                                visible: perfRow.isCustomFps || perfRow.customFpsEditing
                                                Layout.preferredWidth: 56
                                                implicitHeight: 24
                                                radius: Math.min(3, theme.radius)
                                                color: theme.background
                                                border.width: 1
                                                border.color: customFpsField.activeFocus ? theme.accent : theme.border

                                                Label {
                                                    anchors.centerIn: parent
                                                    visible: customFpsField.text.length === 0
                                                    text: "FPS"
                                                    font.pixelSize: theme.textSize - 2
                                                    color: theme.muted
                                                }

                                                TextInput {
                                                    id: customFpsField
                                                    objectName: "customFpsField"
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 6
                                                    anchors.rightMargin: 6
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    horizontalAlignment: TextInput.AlignHCenter
                                                    font.pixelSize: theme.textSize - 2
                                                    color: theme.foreground
                                                    selectionColor: theme.accent
                                                    selectedTextColor: theme.accentForeground
                                                    clip: true
                                                    text: perfRow.isCustomFps ? perfRow.curFps : ""
                                                    validator: IntValidator { bottom: 1; top: 999 }
                                                    onAccepted: {
                                                        perfRow.commitCustomFps()
                                                        focus = false
                                                    }
                                                    onEditingFinished: perfRow.commitCustomFps()
                                                    Keys.onEscapePressed: {
                                                        text = perfRow.isCustomFps ? perfRow.curFps : ""
                                                        perfRow.customFpsEditing = false
                                                        focus = false
                                                    }
                                                }
                                            }

                                            Item { Layout.fillWidth: true }

                                            Label {
                                                text: qsTr("MangoHud")
                                                font.pixelSize: theme.textSize - 1
                                                color: theme.foreground
                                            }
                                            AppSwitch {
                                                checked: win.curGame.hud === "1"
                                                onToggled: function(val) { backend.updateField("hud", val ? "1" : "0") }
                                            }
                                        }
                                    }
                                }
                            }

                            // =================================================
                            // TAB 1: Runner Tools
                            // =================================================
                            Item {
                                Flickable {
                                    anchors.fill: parent
                                    contentWidth: width - toolsSb.gutter
                                    contentHeight: toolsPane.implicitHeight + 28
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    ScrollBar.vertical: AppScrollBar { id: toolsSb }

                                    RunnerToolsPane {
                                        id: toolsPane
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 14
                                        game: win.curGame
                                        tools: backend.selectedTools
                                        onOpenUnrenRequested: dialogs.openUnren()
                                        onOpenLiveEditorRequested: dialogs.openLiveEditor()
                                        onOpenDecrypterRequested: dialogs.openDecrypter()
                                    }
                                }
                            }

                            // =================================================
                            // TAB 2: System & Translation
                            // =================================================
                            Item {
                                Flickable {
                                    anchors.fill: parent
                                    contentWidth: width - sysSb.gutter
                                    contentHeight: sysCol.implicitHeight + 28
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    ScrollBar.vertical: AppScrollBar { id: sysSb }

                                    ColumnLayout {
                                        id: sysCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 14
                                        spacing: 10

                                        // Game Target & GPU
                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: idCol.implicitHeight + 20
                                            radius: theme.radius
                                            color: theme.surface
                                            border.width: 1
                                            border.color: theme.border

                                            ColumnLayout {
                                                id: idCol
                                                anchors.fill: parent
                                                anchors.margins: 10
                                                spacing: 8

                                                Label {
                                                    text: qsTr("Game Target & Hardware")
                                                    font.pixelSize: theme.textSize
                                                    font.bold: true
                                                    color: theme.foreground
                                                }

                                                GridLayout {
                                                    Layout.fillWidth: true
                                                    columns: 2
                                                    columnSpacing: 12
                                                    rowSpacing: 8

                                                    Label { text: qsTr("Name"); font.pixelSize: theme.textSize - 1; color: theme.muted }
                                                    TextField {
                                                        Layout.fillWidth: true
                                                        implicitHeight: 30
                                                        topInset: 0
                                                        bottomInset: 0
                                                        topPadding: 4
                                                        bottomPadding: 4
                                                        font.pixelSize: theme.textSize - 1
                                                        text: win.curGame.name || ""
                                                        onEditingFinished: if (text.trim() !== "") backend.updateField("name", text.trim())
                                                    }

                                                    Label {
                                                        visible: Boolean(backend.selectedTools && backend.selectedTools.detect && backend.selectedTools.detect.candidates && backend.selectedTools.detect.candidates.length > 1)
                                                        text: qsTr("Launch Target")
                                                        font.pixelSize: theme.textSize - 1
                                                        color: theme.muted
                                                    }
                                                    ComboBox {
                                                        visible: Boolean(backend.selectedTools && backend.selectedTools.detect && backend.selectedTools.detect.candidates && backend.selectedTools.detect.candidates.length > 1)
                                                        Layout.fillWidth: true
                                                        implicitHeight: 30
                                                        topInset: 0
                                                        bottomInset: 0
                                                        font.pixelSize: theme.textSize - 1
                                                        Material.roundedScale: theme.radius
                                                        model: (backend.selectedTools && backend.selectedTools.detect && backend.selectedTools.detect.candidates)
                                                               ? backend.selectedTools.detect.candidates
                                                               : []
                                                        textRole: "label"
                                                        currentIndex: {
                                                            const cands = model || []
                                                            const curPath = win.curGame.path || ""
                                                            const curRunner = win.curGame.runner || ""
                                                            for (let i = 0; i < cands.length; ++i) {
                                                                if (cands[i].path === curPath && cands[i].runner === curRunner)
                                                                    return i
                                                            }
                                                            for (let i = 0; i < cands.length; ++i) {
                                                                if (cands[i].path === curPath)
                                                                    return i
                                                            }
                                                            return 0
                                                        }
                                                        onActivated: function(idx) {
                                                            const cands = model || []
                                                            if (idx >= 0 && idx < cands.length)
                                                                backend.selectLaunchTarget(cands[idx].path, cands[idx].runner)
                                                        }
                                                    }

                                                    Label { text: qsTr("Runner"); font.pixelSize: theme.textSize - 1; color: theme.muted }
                                                    ComboBox {
                                                        Layout.fillWidth: true
                                                        implicitHeight: 30
                                                        topInset: 0
                                                        bottomInset: 0
                                                        font.pixelSize: theme.textSize - 1
                                                        Material.roundedScale: theme.radius
                                                        model: [
                                                            { value: "proton", label: qsTr("Proton (Windows)") },
                                                            { value: "rpgmaker", label: qsTr("RPG Maker (MV/MZ)") },
                                                            { value: "native", label: qsTr("Native (Linux)") }
                                                        ]
                                                        textRole: "label"
                                                        currentIndex: {
                                                            const r = win.curGame.runner || "proton"
                                                            return r === "rpgmaker" ? 1 : (r === "native" ? 2 : 0)
                                                        }
                                                        onActivated: function(idx) {
                                                            const vals = ["proton", "rpgmaker", "native"]
                                                            backend.updateField("runner", vals[idx])
                                                        }
                                                    }

                                                    Label { text: qsTr("Location"); font.pixelSize: theme.textSize - 1; color: theme.muted }
                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 6
                                                        TextField {
                                                            Layout.fillWidth: true
                                                            implicitHeight: 30
                                                            topInset: 0
                                                            bottomInset: 0
                                                            topPadding: 4
                                                            bottomPadding: 4
                                                            font.pixelSize: theme.textSize - 1
                                                            text: win.curGame.path || ""
                                                            onEditingFinished: backend.updateField("path", text.trim())
                                                        }
                                                        AppButton {
                                                            text: qsTr("Browse…")
                                                            onClicked: backend.browseSelectedPath()
                                                        }
                                                        AppButton {
                                                            text: qsTr("Re-detect")
                                                            onClicked: backend.redetectSelected()
                                                        }
                                                    }

                                                    Label { text: qsTr("GPU"); font.pixelSize: theme.textSize - 1; color: theme.muted }
                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 6
                                                        ComboBox {
                                                            Layout.fillWidth: true
                                                            implicitHeight: 30
                                                            topInset: 0
                                                            bottomInset: 0
                                                            font.pixelSize: theme.textSize - 1
                                                            Material.roundedScale: theme.radius
                                                            model: backend.gpus
                                                            displayText: {
                                                                void translator.language
                                                                return currentText === "auto (discrete GPU preferred)"
                                                                       ? qsTr("Auto (discrete GPU preferred)")
                                                                       : currentText
                                                            }
                                                            delegate: ItemDelegate {
                                                                required property string modelData
                                                                width: parent ? parent.width : 300
                                                                implicitHeight: 28
                                                                font.pixelSize: theme.textSize - 1
                                                                text: {
                                                                    void translator.language
                                                                    return modelData === "auto (discrete GPU preferred)"
                                                                           ? qsTr("Auto (discrete GPU preferred)")
                                                                           : modelData
                                                                }
                                                            }
                                                            currentIndex: {
                                                                const idx = backend.gpus.indexOf(win.curGame.gpu || "auto (discrete GPU preferred)")
                                                                return idx >= 0 ? idx : 0
                                                            }
                                                            onActivated: function(idx) {
                                                                backend.updateField("gpu", backend.gpus[idx])
                                                            }
                                                        }
                                                        AppButton {
                                                            text: qsTr("Refresh")
                                                            onClicked: backend.refreshGpus()
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Live VN Translation
                                        Rectangle {
                                            Layout.fillWidth: true
                                            visible: win.curGame.runner !== "native"
                                            implicitHeight: trCol.implicitHeight + 20
                                            radius: theme.radius
                                            color: theme.surface
                                            border.width: 1
                                            border.color: theme.border

                                            ColumnLayout {
                                                id: trCol
                                                anchors.fill: parent
                                                anchors.margins: 10
                                                spacing: 8

                                                readonly property var trCfg: win.curGame.translate || ({})
                                                readonly property bool trOn: trCfg.enabled === "1"

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    Label {
                                                        Layout.fillWidth: true
                                                        text: qsTr("Live VN Translation (DeepL + Textbox)")
                                                        font.pixelSize: theme.textSize
                                                        font.bold: true
                                                        color: theme.foreground
                                                    }
                                                    AppSwitch {
                                                        checked: trCol.trOn
                                                        onToggled: function(val) { backend.updateTranslateField("enabled", val ? "1" : "0") }
                                                    }
                                                }

                                                GridLayout {
                                                    Layout.fillWidth: true
                                                    visible: trCol.trOn
                                                    columns: 2
                                                    columnSpacing: 12
                                                    rowSpacing: 8

                                                    Label { text: qsTr("Hook Code"); font.pixelSize: theme.textSize - 1; color: theme.muted }
                                                    TextField {
                                                        Layout.fillWidth: true
                                                        implicitHeight: 30
                                                        topInset: 0
                                                        bottomInset: 0
                                                        topPadding: 4
                                                        bottomPadding: 4
                                                        font.pixelSize: theme.textSize - 1
                                                        placeholderText: qsTr("Optional (e.g. /HQN-4@...)")
                                                        text: trCol.trCfg.hook_code || ""
                                                        onEditingFinished: backend.updateTranslateField("hook_code", text.trim())
                                                    }

                                                    Label { text: qsTr("Saved Thread"); font.pixelSize: theme.textSize - 1; color: theme.muted }
                                                    RowLayout {
                                                        Layout.fillWidth: true
                                                        spacing: 6
                                                        Label {
                                                            Layout.fillWidth: true
                                                            font.pixelSize: theme.textSize - 1
                                                            text: trCol.trCfg.thread ? trCol.trCfg.thread : qsTr("Auto-detect")
                                                            color: trCol.trCfg.thread ? theme.foreground : theme.muted
                                                        }
                                                        AppButton {
                                                            text: qsTr("Pick Thread…")
                                                            onClicked: dialogs.openThreads()
                                                        }
                                                        AppButton {
                                                            text: qsTr("Setup Hooker")
                                                            enabled: !backend.running
                                                            onClicked: backend.launchSelected("translate-setup")
                                                        }
                                                        AppButton {
                                                            text: qsTr("Open Textbox")
                                                            onClicked: backend.openTextbox()
                                                        }
                                                    }
                                                }

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    visible: trCol.trOn
                                                    spacing: 14
                                                    CheckBox {
                                                        text: qsTr("Show DeepL browser")
                                                        font.pixelSize: theme.textSize - 2
                                                        checked: trCol.trCfg.show_browser === "1"
                                                        onToggled: backend.updateTranslateField("show_browser", checked ? "1" : "0")
                                                    }
                                                    CheckBox {
                                                        text: qsTr("Show Textractor (debug)")
                                                        font.pixelSize: theme.textSize - 2
                                                        checked: trCol.trCfg.show_hooker === "1"
                                                        onToggled: backend.updateTranslateField("show_hooker", checked ? "1" : "0")
                                                    }
                                                    Item { Layout.fillWidth: true }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // =================================================
                            // TAB 3: Logs & Command Preview
                            // =================================================
                            Item {
                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 8

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: cmdRow.implicitHeight + 12
                                        radius: theme.radius
                                        color: theme.surface
                                        border.width: 1
                                        border.color: theme.border

                                        RowLayout {
                                            id: cmdRow
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 8
                                            Label {
                                                Layout.fillWidth: true
                                                text: backend.commandPreview || qsTr("No command preview available.")
                                                font.family: "monospace"
                                                font.pixelSize: theme.textSize - 2
                                                wrapMode: Text.WrapAnywhere
                                                color: theme.foreground
                                            }
                                            AppButton {
                                                text: qsTr("Copy")
                                                onClicked: backend.copyCommand()
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label {
                                            text: qsTr("Run Output")
                                            font.bold: true
                                            font.pixelSize: theme.textSize - 1
                                            color: theme.foreground
                                        }
                                        Item { Layout.fillWidth: true }
                                        AppButton {
                                            text: qsTr("Clear")
                                            onClicked: backend.clearLog()
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: theme.radius
                                        color: theme.surface
                                        border.width: 1
                                        border.color: theme.border

                                        ScrollView {
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            clip: true

                                            TextArea {
                                                readOnly: true
                                                wrapMode: TextEdit.Wrap
                                                font.family: "monospace"
                                                font.pixelSize: theme.textSize - 2
                                                color: theme.foreground
                                                background: null
                                                text: win.activeTab === 3
                                                      ? (backend.logText || qsTr("No logs yet."))
                                                      : ""
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- Compact Floating Toast ---
        Rectangle {
            visible: backend.toastMessage.length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            implicitWidth: Math.min(parent.width - 40, toastLbl.implicitWidth + 24)
            implicitHeight: toastLbl.implicitHeight + 10
            radius: Math.min(4, theme.radius)
            color: backend.toastIsError ? theme.danger : theme.accent
            z: 50

            TapHandler { onTapped: backend.dismissToast() }

            Label {
                id: toastLbl
                anchors.centerIn: parent
                width: Math.min(implicitWidth, win.width - 64)
                wrapMode: Text.Wrap
                text: backend.toastMessage
                font.pixelSize: theme.textSize - 2
                font.bold: true
                color: backend.toastIsError ? "#ffffff" : theme.accentForeground
            }
        }
    }

    Dialogs {
        id: dialogs
        objectName: "dialogs"
        anchors.fill: parent
        rightToLeft: win.rightToLeft
    }
}
