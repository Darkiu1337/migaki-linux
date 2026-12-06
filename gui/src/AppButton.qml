import QtQuick
import QtQuick.Controls

// Slim desktop button (28px tall, snappy 60ms hover, zero Android Material padding/ripple lag).
Item {
    id: btn

    property string text: ""
    property bool primary: false
    property bool danger: false
    property bool ghost: false
    property string tooltip: ""

    signal clicked()

    implicitWidth: Math.max(ghost ? 28 : 56, label.implicitWidth + (ghost ? 14 : 20))
    implicitHeight: 28
    opacity: enabled ? 1.0 : 0.42

    Rectangle {
        anchors.fill: parent
        radius: Math.min(4, theme.radius)
        color: {
            if (btn.danger)
                return hover.hovered ? Qt.darker(theme.danger, 1.12) : theme.danger
            if (btn.primary)
                return hover.hovered ? Qt.darker(theme.accent, 1.08) : theme.accent
            if (btn.ghost)
                return hover.hovered ? theme.surfaceRaised : "transparent"
            return hover.hovered ? theme.surfaceRaised : theme.surface
        }
        border.width: (btn.primary || btn.danger || btn.ghost) ? 0 : 1
        border.color: hover.hovered ? theme.accent : theme.border

        Behavior on color { ColorAnimation { duration: 60 } }
    }

    Label {
        id: label
        anchors.centerIn: parent
        text: btn.text
        font.pixelSize: Math.max(11, theme.textSize - 1)
        font.weight: (btn.primary || btn.danger) ? Font.DemiBold : Font.Medium
        color: {
            if (btn.danger) return "#ffffff"
            if (btn.primary) return theme.accentForeground
            return theme.foreground
        }
    }

    HoverHandler {
        id: hover
        enabled: btn.enabled
        cursorShape: btn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        enabled: btn.enabled
        onTapped: btn.clicked()
    }

    ToolTip.visible: btn.tooltip.length > 0 && hover.hovered
    ToolTip.delay: 350
    ToolTip.text: btn.tooltip
}
