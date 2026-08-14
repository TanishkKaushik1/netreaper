import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    Layout.fillWidth: true
    height: 42
    color: "transparent"
    radius: 8

    // Properties set by parent
    required property bool scanning
    required property bool aurActionRunning

    signal closeRequested()
    signal minimizeRequested()
    signal dragged(real dx, real dy)

    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: -8
        color: Theme.surfaceColor
        radius: 8

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 8
            color: Theme.surfaceColor
        }
    }

    // Drag-to-move: sits behind the RowLayout's buttons so it only catches
    // clicks on the empty title bar background, not the buttons themselves.
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.SizeAllCursor
        property point lastPos

        onPressed: (m) => lastPos = Qt.point(m.x, m.y)
        onPositionChanged: (m) => {
            if (pressed) {
                root.dragged(m.x - lastPos.x, m.y - lastPos.y)
                lastPos = Qt.point(m.x, m.y)
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16

        
        Rectangle {
            width: 8; height: 8; radius: 4
            color: (root.scanning || root.aurActionRunning) ? Theme.alertAmber : Theme.neonGreen

            SequentialAnimation on opacity {
                running: root.scanning || root.aurActionRunning
                loops: Animation.Infinite
                NumberAnimation { to: 0.1; duration: 400 }
                NumberAnimation { to: 1.0; duration: 400 }
            }
        }

        Text {
            text: "  NETREAPER"
            font.family: Theme.monoFont
            font.pixelSize: 13
            font.letterSpacing: 2
            color: Theme.neonGreen
            font.bold: true
        }

        Item { Layout.fillWidth: true }

        Text {
            text: (root.scanning || root.aurActionRunning) ? "[ PROCESSING... ]" : "[ ONLINE ]"
            font.family: Theme.monoFont
            font.pixelSize: 11
            color: (root.scanning || root.aurActionRunning) ? Theme.alertAmber : Theme.midGreen
            font.letterSpacing: 1
        }

        Item { width: 16 }

        // Minimize button — background the window anytime, not just mid-install
        Rectangle {
            width: 16; height: 16; radius: 2
            color: "transparent"
            border.color: Theme.midGreen
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "–"
                font.pixelSize: 9
                color: Theme.midGreen
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.minimizeRequested()
            }
        }

        Item { width: 8 }

        // Close button
        Rectangle {
            width: 16; height: 16; radius: 2
            color: "transparent"
            border.color: Theme.alertRed
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "✕"
                font.pixelSize: 9
                color: Theme.alertRed
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeRequested()
            }
        }
    }
}
