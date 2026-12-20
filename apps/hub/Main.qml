// Kiln Hub: modules, curated apps, kernels and updates, all through distroctl.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 920
    height: 640
    minimumWidth: 640
    minimumHeight: 480
    visible: true
    title: "Kiln Hub"

    property var modules: []
    property var apps: []
    property var kernels: []
    property var updates: null      // null = not checked yet
    property string status: ""
    property string lastError: ""

    function refresh(what) {
        if (what === "modules" || what === "all") runner.query("modules", ["module", "list"])
        if (what === "apps" || what === "all") runner.query("apps", ["app", "list"])
        if (what === "kernels" || what === "all") runner.query("kernels", ["kernel", "list"])
    }

    // One change at a time; list views refresh when it ends.
    function change(tag, args, label) {
        log.text = ""
        lastError = ""
        status = label
        runner.change(tag, args)
    }

    Component.onCompleted: refresh("all")

    Connections {
        target: runner
        function onOutput(line) { log.append(line) }
        function onFinished(tag, code, out, err) {
            if (tag === "modules" || tag === "apps" || tag === "kernels" || tag === "updates") {
                if (code !== 0) { lastError = err.trim() || ("distroctl exited with " + code); return }
                try {
                    const v = JSON.parse(out)
                    if (tag === "modules") modules = v
                    else if (tag === "apps") apps = v
                    else if (tag === "kernels") kernels = v
                    else { updates = v; status = "" }
                } catch (e) { lastError = "Could not read distroctl output: " + e }
                return
            }
            // A change finished.
            if (code === 0) status = "Done."
            else if (code === 126 || code === 127) status = "Cancelled: not authorized."
            else { status = "Failed (exit " + code + "). See the log below."; logPane.open = true }
            refresh(tag === "kernel" ? "kernels" : tag === "update" ? "all" : (tag === "app" ? "apps" : "all"))
            if (tag === "update") updates = null
        }
    }

    header: TabBar {
        id: tabs
        currentIndex: initialTab
        TabButton { text: "Software" }
        TabButton { text: "Kernels" }
        TabButton { text: "Updates" }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        Label {
            visible: lastError !== ""
            text: lastError
            color: "#b3261e"
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        StackLayout {
            currentIndex: tabs.currentIndex
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Software: modules first (whole features), then single apps.
            ScrollView {
                clip: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: parent.width
                    spacing: 6

                    Label { text: "Modules"; font.pixelSize: 20; font.bold: true }
                    Label {
                        text: "Whole features. Disabling removes only packages the module installed."
                        opacity: 0.75
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    Repeater {
                        model: modules
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Label { text: modelData.name; font.bold: true }
                                Label { text: modelData.description; opacity: 0.75; wrapMode: Text.Wrap; Layout.fillWidth: true }
                            }
                            Button {
                                text: modelData.enabled ? "Disable" : "Enable"
                                enabled: !runner.busy
                                onClicked: win.change("module", ["module", modelData.enabled ? "disable" : "enable", modelData.id],
                                                      (modelData.enabled ? "Disabling " : "Enabling ") + modelData.name + "…")
                            }
                        }
                    }

                    Label { text: "Apps"; font.pixelSize: 20; font.bold: true; Layout.topMargin: 16 }
                    Repeater {
                        model: apps
                        delegate: ColumnLayout {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            spacing: 2
                            Label {
                                visible: index === 0 || apps[index - 1].category !== modelData.category
                                text: modelData.category
                                font.bold: true
                                opacity: 0.6
                                Layout.topMargin: 8
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Label { text: modelData.name }
                                    Label { text: modelData.description; opacity: 0.75; wrapMode: Text.Wrap; Layout.fillWidth: true }
                                }
                                Button {
                                    text: modelData.installed ? "Remove" : "Install"
                                    enabled: !runner.busy
                                    onClicked: win.change("app", ["app", modelData.installed ? "remove" : "install", modelData.id],
                                                          (modelData.installed ? "Removing " : "Installing ") + modelData.name + "…")
                                }
                            }
                        }
                    }
                }
            }

            // Kernels
            ColumnLayout {
                spacing: 8
                Label {
                    text: "Keep at least two kernels so you can boot the other if one breaks. linux-lts is the usual fallback."
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                Repeater {
                    model: kernels
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Label { text: modelData.name; font.bold: true }
                            Label {
                                text: modelData.running ? "Running · " + modelData.version
                                    : modelData.installed ? "Installed · " + modelData.version : "Not installed"
                                opacity: 0.75
                            }
                        }
                        Button {
                            text: modelData.installed ? "Remove" : "Install"
                            enabled: !runner.busy && !modelData.running
                            onClicked: win.change("kernel", ["kernel", modelData.installed ? "remove" : "install", modelData.name],
                                                  (modelData.installed ? "Removing " : "Installing ") + modelData.name + "…")
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // Updates
            ColumnLayout {
                spacing: 8
                RowLayout {
                    Button {
                        text: "Check for updates"
                        enabled: !runner.busy
                        onClicked: { win.status = "Checking…"; runner.query("updates", ["update", "check"]) }
                    }
                    Button {
                        text: "Update now"
                        enabled: !runner.busy && updates !== null && updates.length > 0
                        onClicked: win.change("update", ["update", "apply"], "Updating the system…")
                    }
                }
                Label {
                    text: updates === null ? "Not checked yet."
                        : updates.length === 0 ? "The system is up to date."
                        : updates.length + " packages can be updated."
                }
                ListView {
                    model: updates || []
                    clip: true
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    delegate: Label {
                        required property var modelData
                        text: modelData.name + "   " + modelData.from + " → " + modelData.to
                    }
                }
            }
        }

        // Status and the output of the last change.
        RowLayout {
            Layout.fillWidth: true
            BusyIndicator { running: runner.busy; visible: runner.busy; implicitWidth: 28; implicitHeight: 28 }
            Label { text: status; Layout.fillWidth: true; elide: Text.ElideRight }
            Button {
                id: logPane
                property bool open: false
                text: open ? "Hide log" : "Show log"
                flat: true
                onClicked: open = !open
            }
        }
        ScrollView {
            visible: logPane.open
            Layout.fillWidth: true
            Layout.preferredHeight: 160
            TextArea {
                id: log
                readOnly: true
                font.family: "monospace"
                wrapMode: TextEdit.Wrap
            }
        }
    }
}
