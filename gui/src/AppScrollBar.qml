import QtQuick
import QtQuick.Controls

// Slim Omarchy-styled vertical scrollbar with a helper `gutter` property
// so scrollable views reserve clean space instead of overlapping content.
ScrollBar {
    id: sb
    policy: ScrollBar.AsNeeded
    implicitWidth: 8
    padding: 1
    visible: size > 0.0 && size < 1.0
    readonly property int gutter: visible ? implicitWidth + 6 : 0

    background: Item {}
    contentItem: Rectangle {
        implicitWidth: 6
        implicitHeight: 28
        radius: 3
        color: sb.pressed
               ? theme.accent
               : (sb.hovered
                  ? theme.muted
                  : Qt.rgba(theme.foreground.r, theme.foreground.g, theme.foreground.b, 0.24))
    }
}
