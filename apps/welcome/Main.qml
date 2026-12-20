// Kiln Welcome: first steps after boot. Every action opens a real tool.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 760
    height: 540
    minimumWidth: 560
    minimumHeight: 460
    visible: true
    title: "Welcome to Kiln Linux"

    // label, detail, program, args; shown only where `show` is true
    readonly property var actions: [
        { label: "Install Kiln", detail: "Put Kiln on this computer", program: "sudo", args: ["-E", "calamares"], show: runner.live },
        { label: "Software & modules", detail: "Gaming, printing, development, apps", program: "kiln-hub", args: ["--tab", "software"], show: true },
        { label: "Check for updates", detail: "Full system upgrade", program: "kiln-hub", args: ["--tab", "updates"], show: !runner.live },
        { label: "Kernels", detail: "Add a fallback kernel such as linux-lts", program: "kiln-hub", args: ["--tab", "kernels"], show: !runner.live },
        { label: "Displays", detail: "Resolution, refresh rate, scaling", program: "kcmshell6", args: ["kcm_kscreen"], show: true },
        { label: "Appearance", detail: "Light or dark, colours, fonts", program: "systemsettings", args: ["kcm_lookandfeel"], show: true }
    ]
    readonly property var links: [
        { label: "Website", url: "https://kilnlinux.org" },
        { label: "Arch Wiki", url: "https://wiki.archlinux.org" }
    ]

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 28
        spacing: 18

        RowLayout {
            spacing: 18
            Image {
                source: "file:///usr/share/icons/hicolor/scalable/apps/kiln.svg"
                sourceSize: Qt.size(72, 72)
                Layout.preferredWidth: 72
                Layout.preferredHeight: 72
            }
            ColumnLayout {
                spacing: 2
                Label { text: "Welcome to Kiln Linux"; font.pixelSize: 28; font.bold: true }
                Label {
                    text: runner.live ? "You are running the live system. Nothing is installed until you choose Install."
                                      : "Arch Linux with the setup done. Here is where to start."
                    opacity: 0.75
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
            }
        }

        GridLayout {
            columns: win.width > 640 ? 2 : 1
            columnSpacing: 12
            rowSpacing: 12
            uniformCellWidths: true
            Layout.fillWidth: true
            Repeater {
                model: actions.filter(a => a.show)
                delegate: Button {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 64
                    leftPadding: 16
                    rightPadding: 16
                    contentItem: ColumnLayout {
                        spacing: 0
                        Label { text: modelData.label; font.bold: true }
                        Label { text: modelData.detail; opacity: 0.75; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                    onClicked: if (!runner.launch(modelData.program, modelData.args)) failed.text = "Could not start " + modelData.program
                }
            }
        }

        Label { id: failed; color: "#b3261e"; visible: text !== "" }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            Repeater {
                model: links
                delegate: Button {
                    required property var modelData
                    text: modelData.label
                    flat: true
                    onClicked: Qt.openUrlExternally(modelData.url)
                }
            }
            Item { Layout.fillWidth: true }
            CheckBox {
                text: "Show at login"
                visible: !runner.live
                checked: runner.autostart()
                onToggled: runner.setAutostart(checked)
            }
            Button { text: "Close"; onClicked: Qt.quit() }
        }
    }
}
