import QtQuick

// Slim desktop toggle switch (34x18px, snappy 65ms transition).
Item {
    id: sw

    property bool checked: false

    signal toggled(bool checked)

    implicitWidth: 34
    implicitHeight: 18
    opacity: enabled ? 1.0 : 0.45

    Rectangle {
        anchors.fill: parent
        radius: 9
        color: sw.checked ? theme.accent : theme.surfaceRaised
        border.width: 1
        border.color: sw.checked ? theme.accent : theme.border

        Behavior on color { ColorAnimation { duration: 65 } }

        Rectangle {
            width: 12
            height: 12
            radius: 6
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? parent.width - width - 3 : 3
            color: sw.checked ? theme.accentForeground : theme.muted

            Behavior on x { NumberAnimation { duration: 65; easing.type: Easing.OutCubic } }
        }
    }

    HoverHandler {
        enabled: sw.enabled
        cursorShape: sw.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        enabled: sw.enabled
        onTapped: sw.toggled(!sw.checked)
    }
}
