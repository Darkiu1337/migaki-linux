import QtQuick

// Slim pill toggle switch with smooth 85ms transition and optional custom accent.
Item {
    id: sw

    property bool checked: false
    property color accentColor: theme.accent

    signal toggled(bool checked)

    implicitWidth: 36
    implicitHeight: 20
    opacity: enabled ? 1.0 : 0.45

    Rectangle {
        anchors.fill: parent
        radius: 10
        color: sw.checked ? sw.accentColor : theme.surfaceRaised
        border.width: 1
        border.color: sw.checked ? sw.accentColor : (swHover.hovered ? theme.borderStrong : theme.border)

        Behavior on color { ColorAnimation { duration: 85 } }
        Behavior on border.color { ColorAnimation { duration: 85 } }

        Rectangle {
            width: 14
            height: 14
            radius: 7
            anchors.verticalCenter: parent.verticalCenter
            x: sw.checked ? parent.width - width - 3 : 3
            color: sw.checked ? theme.accentForeground : theme.muted

            Behavior on x { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 85 } }
        }
    }

    HoverHandler {
        id: swHover
        enabled: sw.enabled
        cursorShape: sw.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        enabled: sw.enabled
        onTapped: sw.toggled(!sw.checked)
    }
}
