// Kiln Welcome: a short tour over a 3D Mars that turns to a new landmark on
// every slide, then setup. Every button opens a real tool.
// Map: NASA / JPL / USGS Viking MDIM 2.1 colour mosaic (public domain).
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1000
    height: 640
    minimumWidth: 760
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

    readonly property var install: ({ label: "Install Kiln", program: "sudo", args: ["-E", "calamares"] })

    // One slide each. place/lat/lon: the landmark the globe turns to (degrees east).
    readonly property var slides: [
        { title: "Welcome to Kiln",
          body: runner.live
              ? "Look around for as long as you like. Nothing on this computer changes until you install and confirm."
              : "Your system is ready. A minute on how Kiln works, then a couple of things to set up.",
          place: "Valles Marineris", lat: -13.9, lon: -59.2 },
        { title: "Everything in one place",
          body: "Apps, modules, kernels and updates live in Kiln Hub. It shows what a change will do before it asks for your password.",
          action: { label: "Open Kiln Hub", program: "kiln-hub", args: [] },
          place: "Tharsis Montes", lat: 1.0, lon: -112.0 },
        { title: "Whole features, one switch",
          body: "Gaming, printing, containers, virtualization: turn a module on and Kiln installs and sets up everything it needs. Turn it off and only what it added goes away.",
          action: { label: "Browse modules", program: "kiln-hub", args: ["--tab", "modules"] },
          place: "Olympus Mons", lat: 18.65, lon: -133.8 },
        { title: "Updates on your terms",
          body: "Kiln checks every day and tells you when updates are ready. Nothing installs by itself: you choose when, from Kiln Hub.",
          action: runner.live ? null : { label: "Check for updates", program: "kiln-hub", args: ["--tab", "updates"] },
          place: "Jezero Crater", lat: 18.4, lon: 77.5 },
        { title: "Power when you want it",
          body: "Switch between Power Saver, Balanced and Performance from the battery icon in the top bar, or with distroctl profile set.",
          place: "Gale Crater", lat: -5.4, lon: 137.8 },
        { title: "Make it yours",
          body: "Set up your screens and pick a look. You can come back to all of this later in System Settings.",
          setup: true,
          place: "Hellas Planitia", lat: -42.4, lon: 70.5 }
    ]
    property int index: 0
    readonly property var slide: slides[index]
    readonly property bool last: index === slides.length - 1

    function start(program, args) {
        failed.text = runner.launch(program, args) ? "" : "Could not start " + program + "."
    }
    function go(i) {
        index = Math.max(0, Math.min(slides.length - 1, i))
        failed.text = ""
    }
    function next() {
        if (!last) go(index + 1)
        else if (runner.live) start(install.program, install.args)
        else Qt.quit()
    }

    // Turn the shortest way round to the landmark.
    property real lon: slides[0].lon
    property real lat: slides[0].lat
    onIndexChanged: {
        let d = ((slide.lon - lon) % 360 + 540) % 360 - 180
        lon += d
        lat = slide.lat
    }
    Behavior on lon { NumberAnimation { duration: 1600; easing.type: Easing.InOutCubic } }
    Behavior on lat { NumberAnimation { duration: 1600; easing.type: Easing.InOutCubic } }

    Item { focus: true; Keys.onRightPressed: win.next(); Keys.onLeftPressed: win.go(win.index - 1); Keys.onEscapePressed: Qt.quit() }

    // The planet: large, on the right, partly beyond the window edge.
    Image { id: map; source: "mars.jpg"; mipmap: true; visible: false; asynchronous: true }
    ShaderEffect {
        id: globe
        width: Math.min(win.height * 1.25, win.width * 0.9)
        height: width
        x: win.width - width * 0.70
        y: (win.height - height) / 2 + win.height * 0.08
        property variant map: map
        property real centerLon: win.lon * Math.PI / 180
        property real centerLat: win.lat * Math.PI / 180
        fragmentShader: "globe.frag.qsb"
        visible: map.status === Image.Ready
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 900 } }
    }
    // Fade the planet into the dark side where the text sits.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(0.035, 0.03, 0.027, 0.96) }
            GradientStop { position: 0.42; color: Qt.rgba(0.035, 0.03, 0.027, 0.55) }
            GradientStop { position: 0.7; color: "transparent" }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 48
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Image {
                source: "file:///usr/share/icons/hicolor/scalable/apps/kiln.svg"
                sourceSize: Qt.size(28, 28)
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
            }
            Label { text: "KILN LINUX · MARS"; color: win.muted; font.family: "IBM Plex Mono"; font.pixelSize: 12; font.letterSpacing: 2 }
            Item { Layout.fillWidth: true }
            Button {
                id: closeBtn
                Accessible.name: "Close"
                onClicked: Qt.quit()
                contentItem: Label { text: "✕"; color: win.bone; font.pixelSize: 13; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                background: Rectangle { implicitWidth: 32; implicitHeight: 32; radius: 16; color: closeBtn.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07) }
            }
        }

        // Slide text: fades and slides in on every change.
        ColumnLayout {
            id: text
            Layout.maximumWidth: 420
            Layout.topMargin: 40
            spacing: 0
            opacity: 1
            transform: Translate { id: shift }
            Label {
                text: win.slide.title
                color: win.bone
                font.family: win.display
                font.pixelSize: 42
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Label {
                text: win.slide.body
                color: win.muted
                font.pixelSize: 15
                lineHeight: 1.25
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.topMargin: 14
            }
            Label {
                visible: !!win.slide.action
                text: win.slide.action ? win.slide.action.label + "  →" : ""
                color: act.containsMouse ? win.bone : win.amber
                font.pixelSize: 14
                font.weight: Font.Medium
                Layout.topMargin: 18
                MouseArea {
                    id: act
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.start(win.slide.action.program, win.slide.action.args)
                }
            }
            // Live system, first slide: the tour is optional.
            Label {
                visible: runner.live && win.index === 0
                text: "Take the tour  →"
                color: tour.containsMouse ? win.bone : win.amber
                font.pixelSize: 14
                font.weight: Font.Medium
                Layout.topMargin: 18
                MouseArea { id: tour; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.go(1) }
            }
            ColumnLayout {
                visible: !!win.slide.setup
                Layout.fillWidth: true
                Layout.topMargin: 22
                spacing: 0
                Repeater {
                    model: [
                        { label: "Displays", detail: "Resolution, refresh rate, scaling", program: "kcmshell6", args: ["kcm_kscreen"] },
                        { label: "Appearance", detail: "Light or dark, colours, fonts", program: "systemsettings", args: ["kcm_lookandfeel"] }
                    ]
                    delegate: ItemDelegate {
                        id: row
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 56
                        leftPadding: 0
                        background: Rectangle {
                            color: row.hovered ? Qt.rgba(1, 1, 1, 0.03) : "transparent"
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.line }
                        }
                        contentItem: RowLayout {
                            ColumnLayout {
                                spacing: 2
                                Layout.fillWidth: true
                                Label { text: row.modelData.label; color: win.bone; font.pixelSize: 15; font.weight: Font.Medium }
                                Label { text: row.modelData.detail; color: win.muted; font.pixelSize: 13 }
                            }
                            Label { text: "→"; color: row.hovered ? win.amber : win.muted; font.pixelSize: 16 }
                        }
                        onClicked: win.start(modelData.program, modelData.args)
                    }
                }
                CheckBox {
                    id: atLogin
                    visible: !runner.live
                    checked: runner.autostart()
                    onToggled: runner.setAutostart(checked)
                    Layout.topMargin: 12
                    leftPadding: 0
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
                    contentItem: Label { text: "Show this at login"; color: win.muted; font.pixelSize: 13; leftPadding: atLogin.indicator.width + atLogin.spacing; verticalAlignment: Text.AlignVCenter }
                }
            }
            Label { id: failed; color: win.amber; visible: text !== ""; Layout.topMargin: 12 }
        }
        SequentialAnimation {
            id: textIn
            NumberAnimation { target: text; property: "opacity"; to: 0; duration: 0 }
            ParallelAnimation {
                NumberAnimation { target: text; property: "opacity"; to: 1; duration: 600; easing.type: Easing.OutCubic }
                NumberAnimation { target: shift; property: "x"; from: 24; to: 0; duration: 600; easing.type: Easing.OutCubic }
            }
        }
        Connections { target: win; function onIndexChanged() { textIn.restart() } }

        Item { Layout.fillHeight: true }

        // Where the globe is pointing.
        Label {
            text: win.slide.place.toUpperCase() + "   " + Math.abs(win.slide.lat).toFixed(1) + "°" + (win.slide.lat >= 0 ? "N" : "S")
                  + "  " + ((win.slide.lon + 360) % 360).toFixed(1) + "°E"
            color: win.muted
            font.family: "IBM Plex Mono"
            font.pixelSize: 11
            font.letterSpacing: 1.5
            Layout.alignment: Qt.AlignRight
            Layout.bottomMargin: 18
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            Button {
                id: back
                visible: win.index > 0
                onClicked: win.go(win.index - 1)
                contentItem: Label { text: "Back"; color: back.hovered ? win.bone : win.muted; font.pixelSize: 14; verticalAlignment: Text.AlignVCenter }
                background: Item { implicitWidth: 56; implicitHeight: 42 }
            }
            Item { Layout.fillWidth: true }
            Row {
                spacing: 6
                Repeater {
                    model: win.slides.length
                    delegate: Rectangle {
                        required property int index
                        width: index === win.index ? 22 : 7
                        height: 7
                        radius: 3.5
                        color: index === win.index ? win.bone : Qt.rgba(1, 1, 1, 0.28)
                        Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: win.go(parent.index) }
                    }
                }
            }
            Item { Layout.fillWidth: true }
            Button {
                id: primary
                text: win.last ? (runner.live ? "Install Kiln" : "Done")
                    : win.index === 0 ? (runner.live ? "Install Kiln" : "Get started") : "Next"
                onClicked: (runner.live && win.index === 0) ? win.start(win.install.program, win.install.args) : win.next()
                contentItem: Label { text: primary.text; color: "#160d08"; font.pixelSize: 14; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                background: Rectangle { implicitWidth: 140; implicitHeight: 42; radius: 8; color: primary.down ? Qt.darker(win.ember, 1.15) : primary.hovered ? win.amber : win.ember }
            }
        }
    }
}
