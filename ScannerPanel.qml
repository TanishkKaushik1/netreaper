import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Io

Rectangle {
    id: panel
    color: Theme.bgColor
    radius: 8
    border.color: Theme.neonGreen
    border.width: 1

    // ── State ──────────────────────────────────────────────────────────────
    property string currentModule:   ""
    property string aurSubTab:       "search"
    property bool   scanning:        false
    property string outputText:      welcomeText()

    onOutputTextChanged: Qt.callLater(function() {
        outputFlickable.contentY = Math.max(0,
            outputFlickable.contentHeight - outputFlickable.height)
    })
    property string aurCurrentVerb: ""
    property bool   tabSwitched:     false
    property bool   aurActionRunning: false
    property bool   sudoPromptVisible: false
    property bool   isWindowVisible: true   // set by shell.qml

    // shell.qml listens to these to actually show/hide the window — we must not
    // assign panel.isWindowVisible directly, since it's one-way bound FROM the
    // window's `visible`; assigning to it would just silently break that binding.
    signal requestHide()
    signal requestShow()
    signal titleBarDragged(real dx, real dy)

    // Emitted when an AUR action finishes — shell.qml should listen to this to
    // un-minimize / raise the window even if the user backgrounded it mid-install.
    signal actionFinished(string verb)

    function notify(title, body) {
        var p = Qt.createQmlObject('import Quickshell.Io; Process {}', panel)
        p.command = ["notify-send", title, body]
        p.running = true
    }

    // ── Helpers ────────────────────────────────────────────────────────────
    function scriptPath() {
        return Qt.resolvedUrl("scan.sh").toString().replace("file://", "")
    }
    function shellEscape(s) {
    return "'" + s.replace(/'/g, "'\\''") + "'"
}

    function welcomeText() {
        return [
            "███╗   ██╗███████╗████████╗██████╗ ███████╗ █████╗ ██████╗ ███████╗██████╗ ",
            "████╗  ██║██╔════╝╚══██╔══╝██╔══██╗██╔════╝██╔══██╗██╔══██╗██╔════╝██╔══██╗",
            "██╔██╗ ██║█████╗     ██║   ██████╔╝█████╗  ███████║██████╔╝█████╗  ██████╔╝",
            "██║╚██╗██║██╔══╝     ██║   ██╔══██╗██╔══╝  ██╔══██║██╔═══╝ ██╔══╝  ██╔══██╗",
            "██║ ╚████║███████╗   ██║   ██║  ██║███████╗██║  ██║██║     ███████╗██║  ██║",
            "╚═╝  ╚═══╝╚══════╝   ╚═╝   ╚═╝  ╚═╝╚══════╝╚═╝  ╚═╝╚═╝     ╚══════╝╚═╝  ╚═╝",
            "",
            "  [ SYSTEM SECURITY SCANNER v1.0 ]  |  mod+Return to open",
            "",
            "  Ready. Choose a module to begin...",
        ].join("\n")
    }

    // Parse raw yay output into aurPackageModel
    function parseAurOutput(text) {
        aurPackageModel.clear()
        let lines = text.split('\n')

        if (panel.aurSubTab === "search") {
            for (let i = 0; i < lines.length; i++) {
                let line = lines[i].trim()
                if (line.length === 0) continue
                let match = line.match(/^([a-z0-9_-]+)\/([a-zA-Z0-9_.-]+)\s+(.*)$/)
                if (match) {
                    let desc = (i + 1 < lines.length && lines[i+1].startsWith("    "))
                        ? lines[++i].trim() : ""
                    aurPackageModel.append({
                        name: match[2], repo: match[1],
                        version: match[3], desc: desc, checked: false
                    })
                }
            }
        } else {
            for (let i = 0; i < lines.length; i++) {
                let line = lines[i].trim()
                if (!line || line.startsWith("[*]") || line.startsWith("---") || line.startsWith("EOF")) continue
                let parts = line.split(/\s+/)
                if (parts.length >= 2)
                    aurPackageModel.append({
                        name: parts[0], repo: "local",
                        version: parts[1], desc: "Installed Package", checked: false
                    })
            }
        }
    }

    // Run a scanner module (non-AUR)
    function runScan(module) {
        if (scanning || aurActionRunning) return

        tabSwitched = (currentModule !== module)
        currentModule = module

        if (module === "aur") {
            aurPackageModel.clear()
            sudoPromptVisible = false
            if (aurSubTab === "search") {
                outputText = "\n  [!] AUR LINK ESTABLISHED.\n\n  > [ SEARCH MODE ]\n  > Type a package name to search the repository.\n"
            } else {
                outputText = "[*] Querying local package database...\n"
                scanning = true
                scanProcess.buffer = ""
                scanProcess.command = ["bash", scriptPath(), "aur", "list"]
                scanProcess.running = true
            }
            aurSearchInput.forceActiveFocus()
            return
        }

        aurPackageModel.clear()
        outputText = "[*] Initializing " + module.toUpperCase() + " scan...\n"
        scanning = true
        scanProcess.buffer = ""
        scanProcess.command = ["bash", scriptPath(), module]
        scanProcess.running = true
    }

    // Run install/remove/update fully inside the app via aurProcess
// Run install/remove/update fully inside the app via aurProcess
function runAurAction(actionStr, pkgs) {
    if (aurActionRunning) return
    aurActionRunning = true
    sudoPromptVisible = false
    aurProcess.rawBuffer = ""

    let pkgList = pkgs.join(" ")
    let verb = actionStr === "remove" ? "REMOVE" : (actionStr === "update" ? "UPDATE" : "INSTALL")
    aurCurrentVerb = verb
    outputText = "[*] " + verb + " » " + pkgList + "\n[*] Running yay inside NetReaper...\n\n"

    let askpassPath = "/tmp/netreaper_askpass.sh"
    let pipePath    = "/tmp/netreaper_sudo_pipe"

    let yayCmd = actionStr === "remove"
        ? "yay -Rns --noconfirm " + pkgList
        : "yay -S --noconfirm --answerdiff None --answeredit None " + pkgList

    let wrapper = [
        "rm -f " + pipePath + " && mkfifo " + pipePath,
        "chmod 700 " + askpassPath + " 2>/dev/null || true",
        "printf '#!/bin/sh\\ncat " + pipePath + "\\n' > " + askpassPath,
        "chmod 700 " + askpassPath,
        "SUDO_ASKPASS=" + askpassPath + " " +
            "HOME=$HOME TERM=dumb " + yayCmd.replace("yay", "yay --sudoflags='-A'") +
            " 2>&1 | sed 's/\\x1b\\[[0-9;]*m//g'",
        "rm -f " + askpassPath + " " + pipePath
    ].join("\n")

    aurProcess.command = ["bash", "-c", wrapper]
    aurProcess.running = true

    Qt.callLater(function() {
        panel.sudoPromptVisible = true
        sudoPrompt.activate()
    })
}

    // Execute action on text-selected package name
    function executeActionOnSelection(actionStr) {
        let selection = outputArea.selectedText.trim()
        if (!selection) {
            outputText = "\n  [!] ERR: No package selected. Double-click a name first.\n" + outputText
            return
        }
        let pkgName = selection.split(" ")[0].split("/").pop()
        runAurAction(actionStr, [pkgName])
    }

    // Execute action on checked packages in the list view
    function executeActionOnChecked(actionStr) {
        let selected = []
        for (let i = 0; i < aurPackageModel.count; i++)
            if (aurPackageModel.get(i).checked)
                selected.push(aurPackageModel.get(i).name)

        if (selected.length === 0) {
            aurPackageModel.clear()
            outputText = "\n  [!] ERR: No packages selected. Check at least one box.\n"
            return
        }
        aurPackageModel.clear()
        runAurAction(actionStr, selected)
    }

    // ── Data model ─────────────────────────────────────────────────────────
    ListModel { id: aurPackageModel }

    // ── Scan process (non-AUR, buffered) ───────────────────────────────────
    Process {
        id: scanProcess
        property string buffer: ""

        onRunningChanged: {
            if (running) return
            if (panel.currentModule === "aur" &&
                (command[3] === "search" || command[3] === "list")) {
                parseAurOutput(buffer)
            } else {
                aurPackageModel.clear()
            }

            if (panel.tabSwitched) {
                panel.outputText = buffer
                outputFlickable.contentY = 0
            } else if (panel.outputText !== buffer) {
                panel.outputText = buffer
            }

            if (aurPackageModel.count > 0)
                panel.outputText = ""

            panel.scanning = false
            buffer = ""
        }

        stdout: SplitParser { onRead: data => scanProcess.buffer += data + "\n" }
        stderr: SplitParser { onRead: data => scanProcess.buffer += "[ERR] " + data + "\n" }
    }

    // ── AUR action process (live streaming + sudo password via stdin) ───────
    Process {
        id: aurProcess
        stdinEnabled: true
        property string rawBuffer: ""  // accumulates chars between newlines for prompt detection

       onRunningChanged: {
    if (running) return
    panel.sudoPromptVisible = false
    panel.aurActionRunning = false
    if (rawBuffer.length > 0) {
        panel.outputText += rawBuffer + "\n"
        rawBuffer = ""
    }

    // ── Done banner ──────────────────────────────────────────────
    panel.outputText += "\n[✓] " + panel.aurCurrentVerb + " COMPLETE.\n"
    panel.notify("NetReaper", panel.aurCurrentVerb + " finished")
    panel.requestShow()                    // pop back up even if backgrounded
    panel.actionFinished(panel.aurCurrentVerb)
    // ─────────────────────────────────────────────────────────────

    if (panel.aurSubTab === "installed")
        Qt.callLater(function() { panel.runScan("aur") })
}
        // stdout + stderr merged via 2>&1 in the command, so only stdout parser needed.
        // SplitParser fires per line (\n delimited). We also watch for sudo prompts
        // by accumulating into rawBuffer and checking after each line.
        stdout: SplitParser {
            onRead: data => {
                // Each `data` here is one complete line (SplitParser strips the \n).
                // Check if the line itself IS a sudo prompt (sometimes prompt arrives
                // as its own line without a trailing newline issue since 2>&1 merges).
                let lower = data.toLowerCase()
                if (lower.indexOf("[sudo] password") !== -1 ||
                    lower.indexOf("password for ") !== -1 ||
                    (lower.indexOf("password") !== -1 && data.trimEnd().endsWith(":"))) {
                    panel.outputText += data + "\n"
                    panel.sudoPromptVisible = true
                    sudoPrompt.activate()
                    return
                }
                panel.outputText += data + "\n"
                // Auto-scroll
                outputFlickable.contentY = Math.max(0,
                    outputFlickable.contentHeight - outputFlickable.height)
            }
        }
    }

    // ── Real-time polling (non-AUR modules) ────────────────────────────────
    Timer {
        id: realTimeTimer
        interval: 3000
        repeat: true
      running: panel.isWindowVisible &&
         panel.currentModule !== "" &&
         panel.currentModule !== "aur" &&
         panel.currentModule !== "nmap" &&
         panel.currentModule !== "lan" && 
         !panel.scanning && !panel.aurActionRunning

        onTriggered: { if (panel.currentModule !== "") panel.runScan(panel.currentModule) }
    }

    // ── Scanline flicker animation ─────────────────────────────────────────
    SequentialAnimation on opacity {
        running: true; loops: Animation.Infinite
        NumberAnimation { to: 0.97; duration: 80 }
        NumberAnimation { to: 1.0;  duration: 80 }
        PauseAnimation  { duration: 4000 }
    }

    // ── Layout ─────────────────────────────────────────────────────────────
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 0
        spacing: 0

        // Title bar
        TitleBar {
            scanning:         panel.scanning
            aurActionRunning: panel.aurActionRunning
            onCloseRequested: {
                if (panel.aurActionRunning || panel.scanning) {
                    // Don't kill an in-flight install — just background the window.
                    panel.requestHide()
                } else {
                    Qt.quit()
                }
            }
            onMinimizeRequested: panel.requestHide()
            onDragged: function(dx, dy) { panel.titleBarDragged(dx, dy) }
        }

        // Divider
        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.neonGreen; opacity: 0.6 }

        // Body: sidebar + content
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Sidebar {
                currentModule: panel.currentModule
                onModuleSelected: function(mid) { panel.runScan(mid) }
            }

            // Vertical divider
            Rectangle { Layout.preferredWidth: 1; Layout.fillHeight: true; color: Theme.neonGreen; opacity: 0.4 }

            // ── Content area ───────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Theme.bgColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    // ── AUR tab nav + search bar ───────────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: panel.currentModule === "aur"

                        // Sub-tabs
                        RowLayout {
                            Layout.fillWidth: true
                            height: 28
                            spacing: 8

                            // SEARCH/INSTALL tab
                            Rectangle {
                                width: 140; height: 28; radius: 4
                                color: panel.aurSubTab === "search" ? Theme.dimGreen : "transparent"
                                border.color: panel.aurSubTab === "search" ? Theme.neonGreen : Theme.dimGreen
                                border.width: 1
                                Text {
                                    text: "[ SEARCH/INSTALL ]"; anchors.centerIn: parent
                                    color: Theme.neonGreen; font.family: Theme.monoFont; font.pixelSize: 10
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { panel.aurSubTab = "search"; panel.runScan("aur") }
                                }
                            }

                            // INSTALLED tab
                            Rectangle {
                                width: 140; height: 28; radius: 4
                                color: panel.aurSubTab === "installed" ? Theme.dimGreen : "transparent"
                                border.color: panel.aurSubTab === "installed" ? Theme.neonGreen : Theme.dimGreen
                                border.width: 1
                                Text {
                                    text: "[ INSTALLED ]"; anchors.centerIn: parent
                                    color: Theme.neonGreen; font.family: Theme.monoFont; font.pixelSize: 10
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { panel.aurSubTab = "installed"; panel.runScan("aur") }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // UPDATE ALL button
                            Rectangle {
                                visible: panel.aurSubTab === "installed"
                                width: 120; height: 28; radius: 4
                                color: "#330000"; border.color: Theme.alertAmber; border.width: 1
                                Text {
                                    text: "[ UPDATE ALL ]"; anchors.centerIn: parent
                                    color: Theme.alertAmber; font.family: Theme.monoFont
                                    font.pixelSize: 10; font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        aurPackageModel.clear()
                                        if (panel.aurActionRunning) return
                                        panel.aurActionRunning = true
                                        panel.sudoPromptVisible = false
                                        aurProcess.rawBuffer = ""
                                        panel.outputText = "[*] SYSTEM UPGRADE » yay -Syu\n[*] Running inside NetReaper...\n\n"
                                        aurProcess.command = ["bash", "-c", "HOME=$HOME TERM=dumb yay -Syu --noconfirm --answerdiff None --answeredit None 2>&1 | sed 's/\\x1b\\[[0-9;]*m//g'"]
                                        aurProcess.running = true
                                    }
                                }
                            }
                        }

                        // Search input
                        Rectangle {
                            Layout.fillWidth: true; height: 32
                            color: "transparent"; border.color: Theme.dimGreen; border.width: 1; radius: 4

                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10

                                Text {
                                    text: "> query: "
                                    color: Theme.neonGreen; font.family: Theme.monoFont; font.pixelSize: 12
                                }

                                TextField {
                                    id: aurSearchInput
                                    Layout.fillWidth: true
                                    color: Theme.neonGreen; font.family: Theme.monoFont; font.pixelSize: 12
                                    background: null
                                    placeholderText: panel.aurSubTab === "search"
                                        ? "type package name  |  'install pkg' to install directly"
                                        : "filter packages  |  'remove pkg' / 'update pkg'"
                                    placeholderTextColor: "#1a4d1a"

                                    onAccepted: {
                                        let raw    = text.trim()
                                        let args   = raw.split(" ")
                                        let action = args[0].toLowerCase()
                                        let target = args.slice(1).join(" ")

                                        // Direct action commands typed into the search box
                                        if (panel.aurSubTab === "search") {
                                            if (action === "install" && target !== "") {
                                                text = ""
                                                aurPackageModel.clear()
                                                panel.runAurAction("install", [target])
                                                return
                                            }
                                            // Otherwise: search
                                            aurPackageModel.clear()
                                            panel.outputText = "[*] Searching AUR for: " + raw + "\n"
                                            panel.scanning = true
                                            scanProcess.buffer = ""
                                            scanProcess.command = ["bash", scriptPath(), "aur", "search", raw]
                                            scanProcess.running = true
                                        } else {
                                            if ((action === "remove" || action === "delete") && target !== "") {
                                                text = ""
                                                aurPackageModel.clear()
                                                panel.runAurAction("remove", [target])
                                                return
                                            }
                                            if ((action === "update" || action === "install") && target !== "") {
                                                text = ""
                                                aurPackageModel.clear()
                                                panel.runAurAction("install", [target])
                                                return
                                            }
                                            // Otherwise: filter list
                                            aurPackageModel.clear()
                                            panel.outputText = "[*] Querying local package database...\n"
                                            panel.scanning = true
                                            scanProcess.buffer = ""
                                            let cmd = ["bash", scriptPath(), "aur", "list"]
                                            if (raw !== "") cmd.push(raw)
                                            scanProcess.command = cmd
                                            scanProcess.running = true
                                        }
                                        text = ""
                                    }
                                }
                            }
                        }
                    } // end AUR nav

                    // ── Package list view (AUR search/installed results) ───
                    AurListView {
                        id: aurListView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: aurPackageModel.count > 0 && !panel.scanning && !panel.aurActionRunning
                        model: aurPackageModel
                    }

                    // ── Live status banner (keeps something visible/moving during installs) ─
                    RowLayout {
                        Layout.fillWidth: true
                        visible: panel.aurActionRunning
                        spacing: 8

                        Rectangle {
                            width: 8; height: 8; radius: 4
                            color: Theme.alertAmber
                            SequentialAnimation on opacity {
                                running: panel.aurActionRunning; loops: Animation.Infinite
                                NumberAnimation { to: 0.2; duration: 500 }
                                NumberAnimation { to: 1.0; duration: 500 }
                            }
                        }
                        Text {
                            text: "[ RUNNING ] " + panel.aurCurrentVerb + " in progress — yay output streaming below…"
                            color: Theme.alertAmber
                            font.family: Theme.monoFont; font.pixelSize: 10
                            Layout.fillWidth: true
                        }
                    }

                    // ── Terminal output (all other modules + AUR raw output) ─
                    Flickable {
                        id: outputFlickable
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        visible: aurPackageModel.count === 0 || panel.scanning || panel.aurActionRunning

                        contentWidth:  outputArea.implicitWidth
                        contentHeight: outputArea.implicitHeight

                        TextEdit {
                            id: outputArea
                            text: panel.outputText
                            readOnly: true
                            font.family: Theme.monoFont
                            font.pixelSize: 12
                            color: Theme.neonGreen
                            selectByMouse: true
                            selectedTextColor: Theme.bgColor
                            selectionColor: Theme.neonGreen
                        }
                    }

                    // ── Action bar (text-selection path — shown when no list) ─
                    RowLayout {
                        Layout.fillWidth: true
                        visible: panel.currentModule === "aur" &&
                                 aurPackageModel.count === 0 &&
                                 !panel.aurActionRunning
                        spacing: 8

                        Text {
                            text: "> Double-click a name to highlight, then pick action →"
                            color: "#1a4d1a"; font.family: Theme.monoFont; font.pixelSize: 11
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            visible: panel.aurSubTab === "search"
                            width: 100; height: 32; radius: 4; color: "#003300"
                            border.color: Theme.neonGreen; border.width: 1
                            Text { text: "[ INSTALL ]"; anchors.centerIn: parent; color: Theme.neonGreen; font.family: Theme.monoFont; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.executeActionOnSelection("install") }
                        }

                        Rectangle {
                            visible: panel.aurSubTab === "installed"
                            width: 100; height: 32; radius: 4; color: "#333300"
                            border.color: Theme.alertAmber; border.width: 1
                            Text { text: "[ UPDATE ]"; anchors.centerIn: parent; color: Theme.alertAmber; font.family: Theme.monoFont; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.executeActionOnSelection("install") }
                        }

                        Rectangle {
                            visible: panel.aurSubTab === "installed"
                            width: 100; height: 32; radius: 4; color: "#330000"
                            border.color: Theme.alertRed; border.width: 1
                            Text { text: "[ DELETE ]"; anchors.centerIn: parent; color: Theme.alertRed; font.family: Theme.monoFont; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.executeActionOnSelection("remove") }
                        }
                    }

                    // ── Action bar (checkbox-selection path — shown when list populated) ─
                    RowLayout {
                        Layout.fillWidth: true
                        visible: panel.currentModule === "aur" &&
                                 aurPackageModel.count > 0 &&
                                 !panel.scanning && !panel.aurActionRunning
                        spacing: 8

                        Text {
                            text: "> " + aurPackageModel.count + " records. Select items to process."
                            color: "#1a4d1a"; font.family: Theme.monoFont; font.pixelSize: 11
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            visible: panel.aurSubTab === "search"
                            width: 100; height: 32; radius: 4; color: "#003300"
                            border.color: Theme.neonGreen; border.width: 1
                            Text { text: "[ INSTALL ]"; anchors.centerIn: parent; color: Theme.neonGreen; font.family: Theme.monoFont; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.executeActionOnChecked("install") }
                        }

                        Rectangle {
                            visible: panel.aurSubTab === "installed"
                            width: 100; height: 32; radius: 4; color: "#333300"
                            border.color: Theme.alertAmber; border.width: 1
                            Text { text: "[ UPDATE ]"; anchors.centerIn: parent; color: Theme.alertAmber; font.family: Theme.monoFont; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.executeActionOnChecked("install") }
                        }

                        Rectangle {
                            visible: panel.aurSubTab === "installed"
                            width: 100; height: 32; radius: 4; color: "#330000"
                            border.color: Theme.alertRed; border.width: 1
                            Text { text: "[ DELETE ]"; anchors.centerIn: parent; color: Theme.alertRed; font.family: Theme.monoFont; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: panel.executeActionOnChecked("remove") }
                        }
                    }
                } // end ColumnLayout content

                // ── Scanline CRT overlay ───────────────────────────────────
                Rectangle {
                    anchors.fill: parent; color: "transparent"; z: 99; enabled: false
                    Rectangle {
                        id: scanLine
                        width: parent.width; height: 2
                        color: Theme.neonGreen; opacity: 0.03
                        NumberAnimation on y { from: 0; to: parent.height; duration: 3000; loops: Animation.Infinite; running: true }
                    }
                }

                // ── Sudo password overlay (slides up from bottom) ──────────
                SudoPrompt {
                    id: sudoPrompt
                    visible: panel.sudoPromptVisible
                    anchors.bottom:       parent.bottom
                    anchors.left:         parent.left
                    anchors.right:        parent.right
                    anchors.margins:      16
                    anchors.bottomMargin: 20
                    z: 200

                    onPasswordSubmitted: function(pwd) {
    // Write password to the named pipe that SUDO_ASKPASS reads from
    var writeProc = Qt.createQmlObject('import Quickshell.Io; Process {}', panel)
    writeProc.command = ["bash", "-c", "printf '%s\\n' " + 
        shellEscape(pwd) + " > /tmp/netreaper_sudo_pipe"]
    writeProc.running = true
    panel.sudoPromptVisible = false
    panel.outputText += "[✓] auth submitted — continuing " + panel.aurCurrentVerb + "...\n\n"
}
                    onCancelled: {
                        aurProcess.running = false
                        panel.sudoPromptVisible = false
                        panel.aurActionRunning = false
                        panel.outputText += "\n[!] Cancelled by user.\n"
                    }
                }

            } // end content Rectangle
        } // end body RowLayout

        // ── Bottom status bar ──────────────────────────────────────────────
        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.neonGreen; opacity: 0.4 }

        Rectangle {
            Layout.fillWidth: true
            height: 26
            color: Theme.surfaceColor

            Rectangle {
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                height: 8; color: Theme.surfaceColor
            }

            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16

                Text {
                    text: "[ auto-sweep: 3s ]  |  [ click ] switch tab  |  [ hidden scroll ] active  |  [ ✕ ] close"
                    font.family: Theme.monoFont; font.pixelSize: 9; color: "#1a4d1a"; font.letterSpacing: 1
                }

                Item { Layout.fillWidth: true }

                Text {
                    id: clock
                    font.family: Theme.monoFont; font.pixelSize: 9; color: Theme.midGreen; font.letterSpacing: 1
                    Timer {
                        running: true; repeat: true; interval: 1000; triggeredOnStart: true
                        onTriggered: clock.text = Qt.formatDateTime(new Date(), "yyyy-MM-dd  hh:mm:ss")
                    }
                }
            }
        }

    } // end ColumnLayout root
}
