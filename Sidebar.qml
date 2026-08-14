import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root
    Layout.preferredWidth: 200
    Layout.fillHeight: true
    color: Theme.surfaceColor

    required property string currentModule

    signal moduleSelected(string moduleId)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        Text {
            text: "> MODULES"
            font.family: Theme.monoFont
            font.pixelSize: 10
            color: Theme.midGreen
            font.letterSpacing: 2
            Layout.bottomMargin: 6
        }

        Repeater {
            model: [
                { id: "summary",     label: "[ SUMMARY ]",     desc: "Quick threat overview" },
                { id: "lan",         label: "[ LAN SCAN ]",    desc: "Sweep local network"   },
                { id: "ports",       label: "[ PORTS ]",       desc: "TCP/UDP listeners"     },
                { id: "nmap",        label: "[ NMAP SCAN ]",   desc: "Deep port scan"        },
                { id: "auth",        label: "[ ANOMALIES ]",   desc: "Failed logins & logs"  },
                { id: "connections", label: "[ CONNECTIONS ]", desc: "Active sessions"       },
                { id: "processes",   label: "[ PROCESSES ]",   desc: "Network processes"     },
                { id: "aur",         label: "[ APP STORE ]",   desc: "AUR Search & Manage"   },
                { id: "interfaces",  label: "[ INTERFACES ]",  desc: "Network adapters"      },
            ]

            Rectangle {
                Layout.fillWidth: true
                height: 48
                radius: 4
                color: root.currentModule === modelData.id
                    ? Theme.dimGreen
                    : hoverArea.containsMouse ? "#0a1a0a" : "transparent"
                border.color: root.currentModule === modelData.id
                    ? Theme.neonGreen
                    : hoverArea.containsMouse ? Theme.midGreen : "transparent"
                border.width: 1

                Behavior on color { ColorAnimation { duration: 80 } }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    spacing: 1

                    Text {
                        text: modelData.label
                        font.family: Theme.monoFont
                        font.pixelSize: 11
                        font.bold: root.currentModule === modelData.id
                        color: root.currentModule === modelData.id ? Theme.neonGreen : Theme.midGreen
                        font.letterSpacing: 1
                    }
                    Text {
                        text: modelData.desc
                        font.family: Theme.monoFont
                        font.pixelSize: 9
                        color: "#336633"
                        font.letterSpacing: 0.5
                    }
                }

                MouseArea {
                    id: hoverArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.moduleSelected(modelData.id)
                }
            }
        }
Rectangle {
    visible: panel.currentModule === "nmap" && !panel.scanning
    width: 120; height: 28; radius: 4
    color: "#003300"; border.color: Theme.neonGreen; border.width: 1
    Text {
        text: "[ RESCAN ]"; anchors.centerIn: parent
        color: Theme.neonGreen; font.family: Theme.monoFont
        font.pixelSize: 10; font.bold: true
    }
    MouseArea {
        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
        onClicked: panel.runScan("nmap")
    }
}
        Item { Layout.fillHeight: true }

        Text {
            text: "> tracking active"
            font.family: Theme.monoFont
            font.pixelSize: 9
            color: "#1a4d1a"
            font.letterSpacing: 1
        }
    }
}
