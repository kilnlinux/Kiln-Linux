// Shown while installing. Plain text slides; no network content.
import QtQuick
import calamares.slideshow 1.0

Presentation {
    id: presentation
    function onActivate() { timer.running = true }
    function onLeave() { timer.running = false }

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
            text: "Desktop: KDE Plasma. Change looks, keyboard and displays in System Settings."
        }
    }
}
