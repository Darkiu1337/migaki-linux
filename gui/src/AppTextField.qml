import QtQuick
import QtQuick.Controls

// Crisp, slim desktop text input matching Migaki's surface & border tokens.
TextField {
    id: field

    property bool showClear: false
    property bool searchStyle: false

    implicitHeight: 34
    topInset: 0
    bottomInset: 0
    leftInset: 0
    rightInset: 0
    topPadding: 5
    bottomPadding: 5
    leftPadding: searchStyle ? 30 : 11
    rightPadding: (showClear && text.length > 0) ? 28 : 11
    font.pixelSize: theme.textSize - 1
    color: theme.foreground
    placeholderTextColor: theme.muted
    selectionColor: Qt.rgba(theme.accent.r, theme.accent.g, theme.accent.b, 0.32)
    selectedTextColor: theme.foreground
    verticalAlignment: TextInput.AlignVCenter

    HoverHandler {
        id: fieldHover
    }

    background: Rectangle {
        radius: theme.radiusSm
        color: field.activeFocus ? theme.background : theme.surfaceRaised
        border.width: 1
        border.color: field.activeFocus
                      ? theme.accent
                      : (fieldHover.hovered ? theme.borderStrong : theme.border)

        Behavior on color { ColorAnimation { duration: 75 } }
        Behavior on border.color { ColorAnimation { duration: 75 } }

        // Minimal vector magnifier when searchStyle is enabled
        Canvas {
            visible: field.searchStyle
            width: 14
            height: 14
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter

            readonly property color iconColor: field.activeFocus ? theme.accent : theme.muted
            onIconColorChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.strokeStyle = iconColor
                ctx.lineWidth = 1.5
                ctx.lineCap = "round"
                ctx.beginPath()
                ctx.arc(6, 6, 4.2, 0, Math.PI * 2)
                ctx.stroke()
                ctx.beginPath()
                ctx.moveTo(9.3, 9.3)
                ctx.lineTo(12.5, 12.5)
                ctx.stroke()
            }
        }
    }

    // Optional clear button for search fields
    Item {
        visible: field.showClear && field.text.length > 0
        width: 22
        height: 22
        anchors.right: parent.right
        anchors.rightMargin: 5
        anchors.verticalCenter: parent.verticalCenter

        Rectangle {
            anchors.fill: parent
            radius: 11
            color: clearHover.hovered ? theme.surfaceHover : "transparent"
        }

        Label {
            anchors.centerIn: parent
            text: "×"
            font.pixelSize: 14
            color: clearHover.hovered ? theme.foreground : theme.muted
        }

        HoverHandler {
            id: clearHover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: {
                field.text = ""
                field.textEdited()
            }
        }
    }
}
