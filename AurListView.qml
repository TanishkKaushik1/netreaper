import QtQuick
import QtQuick.Layouts

ListView {
    id: root
    clip: true
    spacing: 6
    boundsBehavior: Flickable.StopAtBounds

    delegate: Rectangle {
        width: ListView.view.width
        height: 48
        color: model.checked ? Theme.dimGreen : "transparent"
        border.color: Theme.dimGreen
        border.width: 1
        radius: 4

        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 14

            // Checkbox
            Rectangle {
                width: 16; height: 16; radius: 3
                color: model.checked ? Theme.neonGreen : "transparent"
                border.color: Theme.neonGreen; border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "✓"
                    color: Theme.bgColor
                    visible: model.checked
                    font.pixelSize: 10
                    font.bold: true
                }
            }

            // Package info
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                RowLayout {
                    Text {
                        text: model.repo + "/"
                        color: "#336633"
                        font.family: Theme.monoFont; font.pixelSize: 12; font.bold: true
                    }
                    Text {
                        text: model.name
                        color: Theme.neonGreen
                        font.family: Theme.monoFont; font.pixelSize: 12; font.bold: true
                    }
                    Text {
                        text: "  " + model.version
                        color: Theme.alertAmber
                        font.family: Theme.monoFont; font.pixelSize: 11
                    }
                    Item { Layout.fillWidth: true }
                }

                Text {
                    text: model.desc
                    color: Theme.midGreen
                    font.family: Theme.monoFont; font.pixelSize: 10
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: model.checked = !model.checked
        }
    }
}
