// Shown while installing. Text over the default wallpaper (slide.png, rendered
// by scripts/install-theme.sh); no network content.
import QtQuick
import calamares.slideshow 1.0

Presentation {
    id: presentation
    function onActivate() { timer.running = true }
    function onLeave() { timer.running = false }

    Image {
        anchors.fill: parent
        source: "slide.png"
        fillMode: Image.PreserveAspectCrop
        z: -2
    }
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.45
        z: -1
    }

    Timer {
        id: timer
        interval: 8000
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Slide {
        Text {
            anchors.centerIn: parent
            width: parent.width * 0.8
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 20
            color: "@FG@"
            text: "Installing @DISTRO_NAME@.\nThe system is copied from this live medium; no download is needed."
        }
    }
    Slide {
        Text {
            anchors.centerIn: parent
            width: parent.width * 0.8
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 20
            color: "@FG@"
            text: "Add features later with modules:\n\ndistroctl module list\nsudo distroctl module enable gaming"
        }
    }
    Slide {
        Text {
            anchors.centerIn: parent
            width: parent.width * 0.8
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 20
            color: "@FG@"
            text: "Desktop: KDE Plasma. Change looks, keyboard and displays in System Settings."
        }
    }
}
