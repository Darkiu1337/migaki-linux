import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Fast, slim modal popups with transparent backdrop (no white/gray veil),
// full 4-sided Omarchy border, and snappy 65ms opacity transitions.
Item {
    id: dialogs

    required property bool rightToLeft
    property var unrenDialog: null
    property var rpgLiveEditorDialog: null
    property var rpgDecrypterDialog: null

    readonly property bool anyOpen: addDialog.visible || settingsDialog.visible
                                    || doctorDialog.visible || threadDialog.visible
                                    || helpDialog.visible || promptDialog.visible
                                    || deleteDialog.visible
                                    || Boolean(unrenDialog && unrenDialog.visible)
                                    || Boolean(rpgLiveEditorDialog && rpgLiveEditorDialog.visible)
                                    || Boolean(rpgDecrypterDialog && rpgDecrypterDialog.visible)

    function ensureDialog(propName, comp) {
        if (!dialogs[propName]) {
            dialogs[propName] = comp.createObject(dialogs, {
                rightToLeft: Qt.binding(function() { return dialogs.rightToLeft })
            })
        }
        return dialogs[propName]
    }

    function openAdd() { backend.resetAddDraft(); addDialog.open() }
    function openSettings() { settingsDialog.open() }
    function openDoctor() { doctorDialog.open(); backend.runDoctor(false) }
    function openThreads() { threadDialog.open(); backend.startThreadPicker() }
    function toggleHelp() { helpDialog.visible ? helpDialog.close() : helpDialog.open() }
    function openDeleteConfirm() { deleteDialog.open() }
    function openUnren() {
        const d = ensureDialog("unrenDialog", unrenComponent)
        if (d) d.open()
    }
    function openLiveEditor() {
        const d = ensureDialog("rpgLiveEditorDialog", liveEditorComponent)
        if (d) d.open()
    }
    function openDecrypter() {
        const d = ensureDialog("rpgDecrypterDialog", decrypterComponent)
        if (d) d.open()
    }
    function closeActive() {
        if (promptDialog.visible) { promptDialog.close(); return }
        if (deleteDialog.visible) { deleteDialog.close(); return }
        if (rpgLiveEditorDialog && rpgLiveEditorDialog.visible) { rpgLiveEditorDialog.close(); return }
        if (rpgDecrypterDialog && rpgDecrypterDialog.visible) { rpgDecrypterDialog.close(); return }
        if (unrenDialog && unrenDialog.visible) { unrenDialog.close(); return }
        if (threadDialog.visible) { threadDialog.close(); return }
        if (doctorDialog.visible) { doctorDialog.close(); return }
        if (settingsDialog.visible) { settingsDialog.close(); return }
        if (addDialog.visible) { addDialog.close(); return }
        if (helpDialog.visible) { helpDialog.close(); return }
    }

    Connections {
        target: backend
        function onPromptChanged() {
            if (backend.activePrompt && backend.activePrompt.title)
                promptDialog.open()
            else if (promptDialog.opened)
                promptDialog.close()
        }
    }

    // --- Add Game ---
    Dialog {
        id: addDialog
        objectName: "addDialog"
        width: 560
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: "transparent" }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 65 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 50 } }
        background: Rectangle {
            color: theme.background
            border.width: 1
            border.color: theme.accent
            radius: theme.radius
        }

        onOpened: pathField.forceActiveFocus()

        ColumnLayout {
            width: addDialog.availableWidth
            spacing: 14
            LayoutMirroring.enabled: dialogs.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Add Game")
                font.pixelSize: theme.textSize + 4
                font.bold: true
                color: theme.foreground
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                TextField {
                    id: pathField
                    Layout.fillWidth: true
                    implicitHeight: 36
                    topInset: 0
                    bottomInset: 0
                    topPadding: 6
                    bottomPadding: 6
                    font.pixelSize: theme.textSize
                    placeholderText: qsTr("Path to .exe, .sh, or game folder")
                    text: backend.addDraft.path || ""
                    onEditingFinished: backend.inspectAddPath(text)
                    onTextEdited: backend.setAddDraftField("path", text)
                }
                AppButton {
                    text: qsTr("File…")
                    onClicked: backend.browseAddFile()
                }
                AppButton {
                    text: qsTr("Folder…")
                    onClicked: backend.browseAddFolder()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                visible: Boolean(backend.addDraft.detail)
                implicitHeight: detRow.implicitHeight + 12
                radius: Math.min(4, theme.radius)
                color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.12)
                border.width: 1
                border.color: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.35)

                RowLayout {
                    id: detRow
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 8
                    Label {
                        text: qsTr("Detected:")
                        font.bold: true
                        font.pixelSize: theme.textSize - 1
                        color: theme.accent
                    }
                    Label {
                        Layout.fillWidth: true
                        text: backend.addDraft.detail || ""
                        elide: Text.ElideRight
                        font.pixelSize: theme.textSize - 1
                        color: theme.foreground
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: Boolean(backend.addDraft.candidates && backend.addDraft.candidates.length > 1)
                spacing: 12
                Label {
                    text: qsTr("Launch Target")
                    font.pixelSize: theme.textSize
                    color: theme.muted
                }
                ComboBox {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    topInset: 0
                    bottomInset: 0
                    font.pixelSize: theme.textSize
                    Material.roundedScale: theme.radius
                    model: backend.addDraft.candidates || []
                    textRole: "label"
                    currentIndex: {
                        const cands = backend.addDraft.candidates || []
                        const curPath = backend.addDraft.path || ""
                        const curRunner = backend.addDraft.runner || ""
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
                        const cands = backend.addDraft.candidates || []
                        if (idx >= 0 && idx < cands.length)
                            backend.selectAddCandidate(cands[idx].path, cands[idx].runner)
                    }
                }
            }

            TextField {
                id: nameField
                Layout.fillWidth: true
                implicitHeight: 36
                topInset: 0
                bottomInset: 0
                topPadding: 6
                bottomPadding: 6
                font.pixelSize: theme.textSize
                placeholderText: qsTr("Game name")
                text: backend.addDraft.name || ""
                onTextEdited: backend.setAddDraftField("name", text)
                onAccepted: if (backend.commitAddGame()) addDialog.close()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Label { text: qsTr("Runner"); font.pixelSize: theme.textSize; color: theme.muted }
                ComboBox {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    topInset: 0
                    bottomInset: 0
                    font.pixelSize: theme.textSize
                    Material.roundedScale: theme.radius
                    model: [
                        { value: "proton", label: qsTr("Proton (Windows)") },
                        { value: "rpgmaker", label: qsTr("RPG Maker (MV/MZ)") },
                        { value: "native", label: qsTr("Native (Linux)") }
                    ]
                    textRole: "label"
                    currentIndex: {
                        const r = backend.addDraft.runner || "proton"
                        return r === "rpgmaker" ? 1 : (r === "native" ? 2 : 0)
                    }
                    onActivated: function(idx) {
                        const vals = ["proton", "rpgmaker", "native"]
                        backend.setAddDraftField("runner", vals[idx])
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                RowLayout {
                    spacing: 8
                    Label { text: qsTr("Shaders"); font.pixelSize: theme.textSize; color: theme.foreground }
                    AppSwitch {
                        checked: (backend.addDraft.shaders || "1") !== "0"
                        onToggled: function(val) { backend.setAddDraftField("shaders", val ? "1" : "0") }
                    }
                }
                RowLayout {
                    spacing: 8
                    Label { text: qsTr("Upscale"); font.pixelSize: theme.textSize; color: theme.foreground }
                    AppSwitch {
                        checked: backend.addDraft.upscale === "1"
                        onToggled: function(val) { backend.setAddDraftField("upscale", val ? "1" : "0") }
                    }
                }
                Item { Layout.fillWidth: true }
            }

            Label {
                Layout.fillWidth: true
                visible: Boolean(backend.addDraft.error)
                text: backend.addDraft.error || ""
                wrapMode: Text.Wrap
                color: theme.danger
                font.pixelSize: theme.textSize - 1
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 8
                Item { Layout.fillWidth: true }
                AppButton {
                    text: qsTr("Cancel")
                    onClicked: addDialog.close()
                }
                AppButton {
                    primary: true
                    text: qsTr("Add to Library")
                    onClicked: if (backend.commitAddGame()) addDialog.close()
                }
            }
        }
    }

    // --- Settings ---
    Dialog {
        id: settingsDialog
        objectName: "settingsDialog"
        width: 500
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: "transparent" }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 65 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 50 } }
        background: Rectangle {
            color: theme.background
            border.width: 1
            border.color: theme.accent
            radius: theme.radius
        }

        ColumnLayout {
            width: settingsDialog.availableWidth
            spacing: 16
            LayoutMirroring.enabled: dialogs.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Settings")
                font.pixelSize: theme.textSize + 4
                font.bold: true
                color: theme.foreground
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Label {
                    text: qsTr("Language")
                    font.bold: true
                    font.pixelSize: theme.textSize
                    color: theme.foreground
                }
                ComboBox {
                    objectName: "languageCombo"
                    Layout.fillWidth: true
                    implicitHeight: 36
                    topInset: 0
                    bottomInset: 0
                    font.pixelSize: theme.textSize
                    Material.roundedScale: theme.radius
                    model: [
                        { value: "en", label: "English" },
                        { value: "pt-BR", label: "Português (Brasil)" }
                    ]
                    textRole: "label"
                    currentIndex: backend.language === "pt-BR" ? 1 : 0
                    onActivated: function(idx) {
                        const vals = ["en", "pt-BR"]
                        backend.setLanguage(vals[idx])
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Label {
                    text: qsTr("Default Proton Build")
                    font.bold: true
                    font.pixelSize: theme.textSize
                    color: theme.foreground
                }
                ComboBox {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    topInset: 0
                    bottomInset: 0
                    font.pixelSize: theme.textSize
                    Material.roundedScale: theme.radius
                    model: backend.protons
                    textRole: "label"
                    displayText: {
                        void translator.language
                        const cur = currentText || ""
                        return cur === "umu-managed (UMU-Proton)" ? qsTr("umu-managed (UMU-Proton)") : cur
                    }
                    delegate: ItemDelegate {
                        required property var modelData
                        width: parent ? parent.width : 400
                        implicitHeight: 30
                        font.pixelSize: theme.textSize
                        text: {
                            void translator.language
                            const lbl = modelData.label || ""
                            return lbl === "umu-managed (UMU-Proton)" ? qsTr("umu-managed (UMU-Proton)") : lbl
                        }
                    }
                    currentIndex: {
                        const cur = (backend.settings && backend.settings.proton) ? backend.settings.proton : ""
                        for (let i = 0; i < backend.protons.length; ++i) {
                            if (backend.protons[i].value === cur)
                                return i
                        }
                        return 0
                    }
                    onActivated: function(idx) {
                        backend.saveSetting("proton", backend.protons[idx].value)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    spacing: 2
                    Label { text: qsTr("Vulkan GPUs"); font.bold: true; font.pixelSize: theme.textSize; color: theme.foreground }
                    Label {
                        text: qsTr("%Ln GPU(s) detected", "", Math.max(0, backend.gpus.length - 1))
                        font.pixelSize: theme.textSize - 1
                        color: theme.muted
                    }
                }
                Item { Layout.fillWidth: true }
                AppButton {
                    text: qsTr("Refresh GPUs")
                    onClicked: backend.refreshGpus()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label { text: qsTr("Upscaler"); font.bold: true; font.pixelSize: theme.textSize; color: theme.foreground }
                Label {
                    text: backend.gamescopeInstalled
                          ? qsTr("Installed")
                          : qsTr("Not installed — run ./install.sh")
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    font.pixelSize: theme.textSize - 1
                    color: backend.gamescopeInstalled ? theme.success : theme.warning
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                Item { Layout.fillWidth: true }
                AppButton {
                    text: qsTr("Close")
                    onClicked: settingsDialog.close()
                }
            }
        }
    }

    // --- System Doctor ---
    Dialog {
        id: doctorDialog
        objectName: "doctorDialog"
        width: 580
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: "transparent" }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 65 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 50 } }
        background: Rectangle {
            color: theme.background
            border.width: 1
            border.color: theme.accent
            radius: theme.radius
        }

        ColumnLayout {
            width: doctorDialog.availableWidth
            spacing: 12
            LayoutMirroring.enabled: dialogs.rightToLeft
            LayoutMirroring.childrenInherit: true

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label {
                    Layout.fillWidth: true
                    text: qsTr("System Doctor")
                    font.pixelSize: theme.textSize + 4
                    font.bold: true
                    color: theme.foreground
                }
                AppButton {
                    text: qsTr("Re-run")
                    enabled: !backend.doctorRunning
                    onClicked: backend.runDoctor(false)
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 310
                Layout.minimumHeight: 240
                Layout.fillHeight: true
                clip: true
                radius: Math.min(4, theme.radius)
                color: theme.surface
                border.width: 1
                border.color: theme.border

                ListView {
                    anchors.fill: parent
                    anchors.margins: 8
                    clip: true
                    spacing: 3
                    model: backend.doctorRows
                    delegate: RowLayout {
                        required property var modelData
                        width: ListView.view.width
                        spacing: 8

                        Label {
                            text: modelData.status === "ok" ? "✓"
                                  : modelData.status === "fail" ? "✗"
                                  : modelData.status === "skip" ? "–" : "·"
                            font.bold: true
                            color: modelData.status === "ok" ? theme.success
                                   : modelData.status === "fail" ? theme.danger
                                   : modelData.status === "skip" ? theme.warning : theme.muted
                        }
                        Label {
                            Layout.fillWidth: true
                            text: modelData.text || ""
                            wrapMode: Text.Wrap
                            font.pixelSize: theme.textSize - 2
                            color: theme.foreground
                        }
                    }
                }

                Label {
                    anchors.centerIn: parent
                    visible: backend.doctorRunning
                    text: qsTr("Checking system…")
                    font.pixelSize: theme.textSize - 1
                    color: theme.muted
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                AppButton {
                    text: qsTr("Close")
                    onClicked: doctorDialog.close()
                }
            }
        }
    }

    // --- Thread Picker ---
    Dialog {
        id: threadDialog
        objectName: "threadDialog"
        width: 520
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: "transparent" }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 65 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 50 } }
        background: Rectangle {
            color: theme.background
            border.width: 1
            border.color: theme.accent
            radius: theme.radius
        }
        onClosed: backend.stopThreadPicker()

        ColumnLayout {
            width: threadDialog.availableWidth
            spacing: 12
            LayoutMirroring.enabled: dialogs.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Pick Dialogue Thread")
                font.pixelSize: theme.textSize + 4
                font.bold: true
                color: theme.foreground
            }

            Label {
                Layout.fillWidth: true
                visible: Boolean(backend.threadsError)
                text: backend.threadsError
                wrapMode: Text.Wrap
                font.pixelSize: theme.textSize - 1
                color: theme.warning
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 260
                Layout.minimumHeight: 220
                Layout.fillHeight: true
                clip: true
                radius: Math.min(4, theme.radius)
                color: theme.surface
                border.width: 1
                border.color: theme.border

                ListView {
                    anchors.fill: parent
                    anchors.margins: 6
                    clip: true
                    spacing: 4
                    model: backend.liveThreads
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: tCol.implicitHeight + 10
                        radius: Math.min(4, theme.radius)
                        color: modelData.current
                               ? Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.16)
                               : theme.background
                        border.width: 1
                        border.color: modelData.current ? theme.accent : theme.border

                        TapHandler {
                            onTapped: {
                                backend.savePickedThread(modelData.name || String(modelData.num))
                                threadDialog.close()
                            }
                        }

                        ColumnLayout {
                            id: tCol
                            anchors.fill: parent
                            anchors.margins: 5
                            spacing: 2
                            Label {
                                text: "#" + modelData.num + " " + (modelData.name || "") + " (" + modelData.n + ")"
                                font.bold: true
                                font.pixelSize: theme.textSize - 2
                                color: theme.accent
                            }
                            Label {
                                Layout.fillWidth: true
                                text: modelData.last || ""
                                elide: Text.ElideRight
                                font.pixelSize: theme.textSize - 2
                                color: theme.foreground
                            }
                        }
                    }
                }

                Label {
                    anchors.centerIn: parent
                    visible: backend.liveThreads.length === 0 && !backend.threadsError
                    text: qsTr("Waiting for text from ws://127.0.0.1:6677…")
                    font.pixelSize: theme.textSize - 1
                    color: theme.muted
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                AppButton {
                    text: qsTr("Cancel")
                    onClicked: threadDialog.close()
                }
            }
        }
    }

    // --- Runtime Confirmation Prompt ---
    Dialog {
        id: promptDialog
        objectName: "promptDialog"
        width: 460
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: "transparent" }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 65 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 50 } }
        background: Rectangle {
            color: theme.background
            border.width: 1
            border.color: theme.accent
            radius: theme.radius
        }
        onRejected: backend.resolvePrompt(-1)

        ColumnLayout {
            width: promptDialog.availableWidth
            spacing: 14
            LayoutMirroring.enabled: dialogs.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: backend.activePrompt.title || ""
                font.pixelSize: theme.textSize + 3
                font.bold: true
                color: theme.foreground
            }

            Label {
                Layout.fillWidth: true
                text: backend.activePrompt.text || ""
                wrapMode: Text.Wrap
                font.pixelSize: theme.textSize
                color: theme.foreground
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Item { Layout.fillWidth: true }
                Repeater {
                    model: backend.activePrompt.buttons || []
                    AppButton {
                        required property string modelData
                        required property int index
                        primary: index === 0
                        text: modelData
                        onClicked: backend.resolvePrompt(index)
                    }
                }
            }
        }
    }

    // --- Delete Confirmation ---
    Dialog {
        id: deleteDialog
        objectName: "deleteDialog"
        width: 440
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: "transparent" }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 65 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 50 } }
        background: Rectangle {
            color: theme.background
            border.width: 1
            border.color: theme.danger
            radius: theme.radius
        }

        ColumnLayout {
            width: deleteDialog.availableWidth
            spacing: 14
            LayoutMirroring.enabled: dialogs.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Remove Game")
                font.pixelSize: theme.textSize + 3
                font.bold: true
                color: theme.foreground
            }

            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.pixelSize: theme.textSize
                text: qsTr("Remove \"%1\" from your library? Game files on disk are not deleted.")
                          .arg(backend.selectedGame.name || "")
                color: theme.foreground
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Item { Layout.fillWidth: true }
                AppButton {
                    text: qsTr("Cancel")
                    onClicked: deleteDialog.close()
                }
                AppButton {
                    danger: true
                    text: qsTr("Remove")
                    onClicked: {
                        backend.removeSelectedGame()
                        deleteDialog.close()
                    }
                }
            }
        }
    }

    // --- Keyboard Shortcuts Overlay (?) ---
    Dialog {
        id: helpDialog
        objectName: "helpDialog"
        width: 420
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        Overlay.modal: Rectangle { color: "transparent" }
        enter: Transition { NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 65 } }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 50 } }
        background: Rectangle {
            color: theme.background
            border.width: 1
            border.color: theme.accent
            radius: theme.radius
        }

        ColumnLayout {
            width: helpDialog.availableWidth
            spacing: 8
            LayoutMirroring.enabled: dialogs.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Keyboard Shortcuts")
                font.pixelSize: theme.textSize + 3
                font.bold: true
                color: theme.foreground
                Layout.bottomMargin: 4
            }

            Repeater {
                model: [
                    { key: "Space", desc: qsTr("Launch or stop selected game") },
                    { key: "U", desc: qsTr("Launch unfiltered A/B comparison") },
                    { key: "N", desc: qsTr("Add a new game") },
                    { key: "/", desc: qsTr("Search library") },
                    { key: "Up / Down", desc: qsTr("Select previous / next game") },
                    { key: "1 – 4", desc: qsTr("Switch detail section tab") },
                    { key: "D", desc: qsTr("Open System Doctor") },
                    { key: ",", desc: qsTr("Open Settings") },
                    { key: "?", desc: qsTr("Show or hide shortcuts") },
                    { key: "Q", desc: qsTr("Quit Migaki") }
                ]
                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        implicitWidth: 74
                        implicitHeight: 22
                        radius: Math.min(3, theme.radius)
                        color: theme.surface
                        border.width: 1
                        border.color: theme.border
                        Label {
                            anchors.centerIn: parent
                            text: modelData.key
                            font.bold: true
                            font.pixelSize: theme.textSize - 2
                            color: theme.accent
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: modelData.desc
                        font.pixelSize: theme.textSize - 2
                        color: theme.foreground
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                Item { Layout.fillWidth: true }
                AppButton {
                    text: qsTr("Close")
                    onClicked: helpDialog.close()
                }
            }
        }
    }

    Component {
        id: unrenComponent
        UnRenDialog {}
    }

    Component {
        id: liveEditorComponent
        RpgLiveEditorDialog {}
    }

    Component {
        id: decrypterComponent
        RpgDecrypterDialog {}
    }
}
