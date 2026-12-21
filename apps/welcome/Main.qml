// Kiln Welcome: first steps after boot. A card over the Kiln wallpaper with one
// main action (Install on the live system, Kiln Hub after install) and a short
// list of next steps. Every action opens a real tool.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 980
    height: 640
    minimumWidth: 720
    minimumHeight: 560
    visible: true
    title: "Welcome to Kiln Linux"
    color: "#090807"

    // Kiln palette (website: src/styles/global.css).
    readonly property color bone: "#f5f0e9"
    readonly property color muted: "#a79a91"
    readonly property color ember: "#e76b36"
    readonly property color amber: "#ff985f"
    readonly property color line: Qt.rgba(245 / 255, 240 / 255, 233 / 255, 0.12)

    // Sora ships with the login screen theme; without it the system font is used.
    FontLoader { id: sora; source: "file:///usr/share/sddm/themes/kiln/fonts/sora.woff2" }
    readonly property string display: sora.status === FontLoader.Ready ? sora.font.family : Qt.application.font.family

    // label, detail, program, args; shown only where `show` is true
    readonly property var actions: [
        { label: "Software & modules", detail: "Gaming, printing, development, apps", program: "kiln-hub", args: ["--tab", "apps"], show: true },
        { label: "Check for updates", detail: "Full system upgrade", program: "kiln-hub", args: ["--tab", "updates"], show: !runner.live },
        { label: "Kernels", detail: "Add a fallback kernel such as linux-lts", program: "kiln-hub", args: ["--tab", "kernels"], show: !runner.live },
        { label: "Displays", detail: "Resolution, refresh rate, scaling", program: "kcmshell6", args: ["kcm_kscreen"], show: true },
        { label: "Appearance", detail: "Light or dark, colours, fonts", program: "systemsettings", args: ["kcm_lookandfeel"], show: true }
    ]
    readonly property var primary: runner.live
        ? { label: "Install Kiln", program: "sudo", args: ["-E", "calamares"] }
        : { label: "Open Kiln Hub", program: "kiln-hub", args: [] }

    function start(program, args) {
        failed.text = runner.launch(program, args) ? "" : "Could not start " + program + "."
    }

    // Wallpaper, darkened so the card and text stay readable on any image.
    Image {
        anchors.fill: parent
        source: "file:///usr/share/kiln/background.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0.035, 0.03, 0.027, 0.55) }
            GradientStop { position: 1; color: Qt.rgba(0.035, 0.03, 0.027, 0.85) }
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 860)
        height: Math.min(parent.height - 64, 540)
        radius: 14
        color: Qt.rgba(16 / 255, 14 / 255, 13 / 255, 0.86)
        border.color: win.line

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 40
            spacing: 0

            RowLayout {
                spacing: 10
                Image {
                    source: "file:///usr/share/icons/hicolor/scalable/apps/kiln.svg"
                    sourceSize: Qt.size(28, 28)
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                }
                Label {
                    text: "KILN LINUX · MARS"
                    color: win.muted
                    font.family: "IBM Plex Mono"
                    font.pixelSize: 12
                    font.letterSpacing: 2
                }
            }

            Label {
                text: runner.live ? "Welcome to Kiln" : "Welcome home"
                color: win.bone
                font.family: win.display
                font.pixelSize: 44
                font.weight: Font.DemiBold
                Layout.topMargin: 28
            }
            Label {
                text: runner.live
                    ? "Look around for as long as you like. Nothing on this computer changes until you install and confirm."
                    : "Arch Linux with the setup done. A few places worth visiting first:"
                color: win.muted
                font.pixelSize: 15
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.maximumWidth: 520
                Layout.topMargin: 10
            }

            // Next steps: quiet rows, so the main button stays the obvious choice.
            GridLayout {
                columns: card.width > 700 ? 2 : 1
                columnSpacing: 24
                rowSpacing: 0
                Layout.fillWidth: true
                Layout.topMargin: 28
                Repeater {
                    model: win.actions.filter(a => a.show)
                    delegate: ItemDelegate {
                        id: row
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 60
                        leftPadding: 0
                        rightPadding: 4
                        background: Rectangle {
                            color: row.hovered ? Qt.rgba(1, 1, 1, 0.03) : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.line }
                        }
                        contentItem: RowLayout {
                            ColumnLayout {
                                spacing: 2
                                Layout.fillWidth: true
                                Label { text: row.modelData.label; color: win.bone; font.pixelSize: 15; font.weight: Font.Medium }
                                Label { text: row.modelData.detail; color: win.muted; font.pixelSize: 13; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            Label { text: "→"; color: row.hovered ? win.amber : win.muted; font.pixelSize: 16 }
                        }
                        onClicked: win.start(modelData.program, modelData.args)
                    }
                }
            }

            Label { id: failed; color: win.amber; visible: text !== ""; Layout.topMargin: 10 }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 18
                Repeater {
                    model: [
                        { label: "kilnlinux.org", url: "https://kilnlinux.org" },
                        { label: "Arch Wiki", url: "https://wiki.archlinux.org" }
                    ]
                    delegate: Label {
                        required property var modelData
                        text: modelData.label
                        color: link.containsMouse ? win.amber : win.muted
                        font.pixelSize: 13
                        MouseArea {
                            id: link
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Qt.openUrlExternally(parent.modelData.url)
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                CheckBox {
                    id: atLogin
                    visible: !runner.live
                    checked: runner.autostart()
                    onToggled: runner.setAutostart(checked)
                    spacing: 8
                    indicator: Rectangle {
                        x: atLogin.leftPadding
                        y: (atLogin.height - height) / 2
                        implicitWidth: 16
                        implicitHeight: 16
                        radius: 4
                        color: atLogin.checked ? win.ember : "transparent"
                        border.color: atLogin.checked ? win.ember : win.muted
                        Label { anchors.centerIn: parent; text: "✓"; visible: atLogin.checked; color: "#160d08"; font.pixelSize: 11; font.bold: true }
                    }
                    contentItem: Label { text: "Show at login"; color: win.muted; font.pixelSize: 13; leftPadding: atLogin.indicator.width + atLogin.spacing; verticalAlignment: Text.AlignVCenter }
                }
                Button {
                    id: close
                    text: "Close"
                    onClicked: Qt.quit()
                    contentItem: Label { text: close.text; color: win.bone; font.pixelSize: 14; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { implicitWidth: 92; implicitHeight: 42; radius: 8; color: "transparent"; border.color: close.hovered ? win.muted : win.line }
                }
                Button {
                    id: go
                    text: win.primary.label
                    onClicked: win.start(win.primary.program, win.primary.args)
                    contentItem: Label { text: go.text; color: "#160d08"; font.pixelSize: 14; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { implicitWidth: 156; implicitHeight: 42; radius: 8; color: go.down ? Qt.darker(win.ember, 1.15) : go.hovered ? win.amber : win.ember }
                }
            }
        }
    }
}
