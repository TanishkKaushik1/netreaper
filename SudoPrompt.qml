import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

Rectangle {
    id: root
    height: 72
    radius: 6
    color: "#020a02"
    border.color: Theme.alertAmber
    border.width: 1

    signal passwordSubmitted(string pwd)
    signal cancelled()

    function activate() {
        pwdField.forceActiveFocus()
        pwdField.text = ""
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        Text {
            text: "⚠  SUDO AUTH REQUIRED — enter password below"
            color: Theme.alertAmber
            font.family: Theme.monoFont
            font.pixelSize: 10
            font.letterSpacing: 1
            font.bold: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "PASSWORD ›"
                color: Theme.alertAmber
                font.family: Theme.monoFont
                font.pixelSize: 11
                font.bold: true
            }

            TextField {
                id: pwdField
                Layout.fillWidth: true
                echoMode: TextInput.Password
                color: Theme.neonGreen
                font.family: Theme.monoFont
                font.pixelSize: 12
                background: Rectangle {
                    color: "transparent"
                    border.color: Theme.neonGreen
                    border.width: 1
                    radius: 3
                }
                placeholderText: "type password and press Enter"
                placeholderTextColor: "#1a4d1a"
                onAccepted: {
                    root.passwordSubmitted(text)
                    text = ""
                }
            }

            // Cancel button
            Rectangle {
                width: 60; height: 28; radius: 3
                color: "#1a0000"
                border.color: Theme.alertRed; border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "CANCEL"
                    color: Theme.alertRed
                    font.family: Theme.monoFont
                    font.pixelSize: 10
                    font.bold: true
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cancelled()
                }
            }
        }
    }
}
