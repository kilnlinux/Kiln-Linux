// Shown while installing: one glass card per feature, each with a real
// screenshot (slide-*.png, made by scripts/slides.py) over the default
// wallpaper (slide.png, rendered by scripts/install-theme.sh). No network content.
// Colours are Kiln Hub's tokens (apps/control-hub/hub/Tokens.qml); text on the
// card is at least 7:1 even over the wallpaper's brightest pixels.
import QtQuick
import calamares.slideshow 1.0

Presentation {
    id: presentation
    function onActivate() { timer.running = true }
    function onLeave() { timer.running = false }

    readonly property real margin: Math.max(12, Math.min(width, height) * 0.035)
    readonly property real pad: 20

    // One feature: screenshot on top, headline and one sentence below.
    component Feature: Slide {
        id: feature
        property string image
        property string headline
        property string body
        anchors.fill: parent

        Item {
            anchors.fill: parent
            anchors.margins: presentation.margin + presentation.pad

            Image {
                anchors { top: parent.top; left: parent.left; right: parent.right; bottom: copy.top; bottomMargin: 16 }
                source: feature.image
                fillMode: Image.PreserveAspectFit
                mipmap: true
                asynchronous: true
            }
            Column {
                id: copy
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; rightMargin: 64 }
                spacing: 4
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: feature.headline
                    color: "@FG@"
                    font { family: "Instrument Sans"; pixelSize: 22; weight: Font.DemiBold }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: feature.body
                    color: "#e3c9bd"
                    lineHeight: 1.15
                    font { family: "Instrument Sans"; pixelSize: 15 }
                }
            }
        }
    }

    Image {
        anchors.fill: parent
        source: "slide.png"
        fillMode: Image.PreserveAspectCrop
        z: -3
    }
    Rectangle {
        anchors.fill: parent
        color: "@BG@"
        opacity: 0.55
        z: -2
    }
    // Glass card: no blur behind QML here, so the tint is dense enough to read on.
    Rectangle {
        id: card
        anchors.fill: parent
        anchors.margins: presentation.margin
        radius: 28
        color: Qt.rgba(42 / 255, 24 / 255, 19 / 255, 0.9)
        border { width: 1; color: Qt.rgba(1, 220 / 255, 200 / 255, 0.14) }
        z: -1
    }
    // Which slide is showing.
    Row {
        anchors { right: card.right; bottom: card.bottom; margins: presentation.pad + 6 }
        spacing: 6
        z: 1
        Repeater {
            model: presentation.slides.length
            Rectangle {
                width: index === presentation.currentSlide ? 18 : 6
                height: 6
                radius: 3
                color: index === presentation.currentSlide ? "@ACCENT@" : Qt.rgba(1, 220 / 255, 200 / 255, 0.3)
                Behavior on width { NumberAnimation { duration: 200 } }
            }
        }
    }

    Timer {
        id: timer
        interval: 9000
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Feature {
        image: "slide-desktop.png"
        headline: "Welcome to @DISTRO_NAME@"
        body: "KDE Plasma in the Kiln look: glass panels, rounded controls and one typeface, all adjustable in System Settings."
    }
    Feature {
        image: "slide-apps.png"
        headline: "Apps in one click"
        body: "Kiln Hub installs and removes popular apps, from browsers to chat, without a terminal."
    }
    Feature {
        image: "slide-modules.png"
        headline: "Whole features, one switch"
        body: "Modules such as Gaming, Docker or Printing add packages, services and settings together, and remove only what they added."
    }
    Feature {
        image: "slide-updates.png"
        headline: "Updates you can undo"
        body: "A notifier tells you when updates are ready, and on Btrfs every update is snapshotted, so the system as it was boots from the menu."
    }
    Feature {
        image: "slide-terminal.png"
        headline: "Plain Arch underneath"
        body: "pacman, the Arch repositories and the Arch Wiki work as usual, and kilnctl does from the terminal what Kiln Hub does."
    }
}
