// Kiln login screen for SDDM (Qt 6, Theme-API 2.0): the time over the dimmed
// wallpaper and a glass card with the user and password; session and power as
// chips in the bottom corners. Glass, minimal, Material 3 (see DECISIONS.md):
// colours from the Kiln palette, one typeface (Instrument Sans, installed to
// /usr/share/fonts/kiln; the default sans if missing). Typing goes straight
// into the password.
// Blur needs the GPU: with the software renderer SDDM falls back to, shader
// effects render black, so the card is then a solid tinted surface instead.
// theme.conf (written by scripts/install-theme.sh) supplies the background and photo credit.
// Context objects from SDDM: sddm, userModel, sessionModel, keyboard, config.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects
import QtQuick.Layouts

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#1c110b"

    // Palette (scripts/palette.py and the approved Kiln look).
    readonly property color text1: "#fff4ee"
    readonly property color text2: "#d6b8ac"
    readonly property color primary: "#ffb599"
    readonly property color textOnPrimary: "#5a1b00"
    readonly property color primaryContainer: Qt.rgba(1, 0.63, 0.47, 0.24)
    readonly property color fill: Qt.rgba(1, 0.94, 0.91, 0.07)        // fields, chips
    readonly property color outline: Qt.rgba(1, 0.82, 0.75, 0.22)
    readonly property color glassBorder: Qt.rgba(1, 0.86, 0.78, 0.14)
    readonly property bool blur: GraphicsInfo.api !== GraphicsInfo.Software
    // one unit = 1 px on a 1080p screen, scaled for others, never below 0.75
    readonly property real u: Math.max(0.75, Math.min(width / 1920, height / 1080))
    readonly property string sans: "Instrument Sans"

    property string message: ""
    property date now: new Date()

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.message = "Wrong password"
            password.text = ""
            password.forceActiveFocus()
        }
        function onLoginSucceeded() { root.message = "" }
    }

    function login() {
        if (users.currentItem)
            sddm.login(users.currentItem.userName, password.text, session.currentIndex)
    }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    // A plain overlay, not a shader effect: works with the software renderer.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.11, 0.067, 0.043, 0.45)
    }
    MouseArea {
        anchors.fill: parent
        onClicked: password.forceActiveFocus()
    }

    // The wallpaper blurred behind the card, cut to the card's shape (GPU only).
    Item {
        id: cardMask
        anchors.fill: parent
        visible: false
        layer.enabled: root.blur
        Rectangle {
            x: card.x; y: card.y; width: card.width; height: card.height
            radius: card.radius
        }
    }
    Loader {
        anchors.fill: parent
        active: root.blur && wallpaper.status === Image.Ready
        sourceComponent: MultiEffect {
            source: wallpaper
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 64
            blur: 0.9
            // a little darker and greyer than the wallpaper, so text on the glass stays readable
            brightness: -0.25
            saturation: -0.1
            maskEnabled: true
            maskSource: cardMask
        }
    }

    // Logo and name, top left (theme.conf: logo, productName).
    Row {
        anchors { left: parent.left; top: parent.top; margins: 32 * root.u }
        spacing: 10 * root.u
        Image {
            anchors.verticalCenter: parent.verticalCenter
            source: config.logo !== undefined ? config.logo : ""
            width: 30 * root.u
            height: width
            sourceSize { width: width * 2; height: height * 2 }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: config.productName !== undefined ? config.productName : ""
            color: root.text1
            font { family: root.sans; pixelSize: 17 * root.u; weight: Font.DemiBold }
        }
    }

    // Time and date above the card.
    Column {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: card.top; bottomMargin: 28 * root.u }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
            color: root.text1
            font { family: root.sans; pixelSize: 72 * root.u; weight: Font.Medium }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.locale().toString(root.now, "dddd d MMMM")
            color: root.text2
            font { family: root.sans; pixelSize: 17 * root.u }
        }
    }

    Rectangle {
        id: card
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: 70 * root.u }
        width: 380 * root.u
        height: content.implicitHeight + 2 * 28 * root.u
        radius: 28 * root.u
        // Glass over the blur; without blur a denser tint keeps text readable.
        color: Qt.rgba(0.11, 0.055, 0.047, root.blur ? 0.42 : 0.78)
        border { width: 1; color: root.glassBorder }

        ColumnLayout {
            id: content
            anchors { fill: parent; margins: 28 * root.u }
            spacing: 0

            // User: one at a time, arrows when there are several.
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 18 * root.u
                spacing: 8 * root.u
                RoundButton {
                    id: prev
                    visible: userModel.count > 1
                    Accessible.name: "Previous user"
                    onClicked: { users.currentIndex = (users.currentIndex - 1 + userModel.count) % userModel.count; password.forceActiveFocus() }
                    contentItem: Text { text: "‹"; color: root.text2; font { family: root.sans; pixelSize: 20 * root.u }
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { implicitWidth: 32 * root.u; implicitHeight: 32 * root.u; radius: width / 2
                                            color: prev.hovered ? root.fill : "transparent" }
                }
                ListView {
                    id: users
                    model: userModel
                    currentIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
                    orientation: ListView.Horizontal
                    interactive: false
                    clip: true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32 * root.u
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    highlightMoveDuration: 0
                    delegate: Item {
                        required property string name
                        required property string realName
                        readonly property string userName: name
                        width: users.width
                        height: users.height
                        Text {
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: parent.realName !== "" ? parent.realName : parent.name
                            color: root.text1
                            elide: Text.ElideRight
                            font { family: root.sans; pixelSize: 22 * root.u; weight: Font.DemiBold }
                        }
                    }
                }
                RoundButton {
                    id: next
                    visible: userModel.count > 1
                    Accessible.name: "Next user"
                    onClicked: { users.currentIndex = (users.currentIndex + 1) % userModel.count; password.forceActiveFocus() }
                    contentItem: Text { text: "›"; color: root.text2; font { family: root.sans; pixelSize: 20 * root.u }
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { implicitWidth: 32 * root.u; implicitHeight: 32 * root.u; radius: width / 2
                                            color: next.hovered ? root.fill : "transparent" }
                }
            }

            TextField {
                id: password
                Layout.fillWidth: true
                Layout.preferredHeight: 44 * root.u
                echoMode: TextInput.Password
                leftPadding: 18 * root.u
                rightPadding: 18 * root.u
                placeholderText: "Password"
                placeholderTextColor: root.text2
                color: root.text1
                selectionColor: root.primary
                selectedTextColor: root.textOnPrimary
                font { family: root.sans; pixelSize: 15 * root.u }
                focus: true
                onAccepted: root.login()
                onTextEdited: root.message = ""
                background: Rectangle {
                    radius: height / 2
                    color: root.fill
                    border { width: password.activeFocus ? 2 : 1; color: password.activeFocus ? root.primary : root.outline }
                }
            }

            Button {
                id: signIn
                Layout.fillWidth: true
                Layout.topMargin: 12 * root.u
                text: "Sign in"
                onClicked: root.login()
                contentItem: Text {
                    text: signIn.text
                    color: root.textOnPrimary
                    font { family: root.sans; pixelSize: 15 * root.u; weight: Font.DemiBold }
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    implicitHeight: 44 * root.u
                    radius: height / 2
                    color: signIn.down ? Qt.darker(root.primary, 1.12) : signIn.hovered ? Qt.lighter(root.primary, 1.06) : root.primary
                }
            }

        }
    }
    // Wrong password, Caps Lock: a tinted pill under the card.
    Rectangle {
        anchors { horizontalCenter: card.horizontalCenter; top: card.bottom; topMargin: 16 * root.u }
        visible: note.text !== ""
        width: note.implicitWidth + 32 * root.u
        height: 32 * root.u
        radius: height / 2
        color: Qt.rgba(0.11, 0.055, 0.047, 0.72)
        Text {
            id: note
            anchors.centerIn: parent
            text: root.message !== "" ? root.message : (keyboard.capsLock ? "Caps Lock is on" : "")
            color: root.primary
            font { family: root.sans; pixelSize: 14 * root.u; weight: Font.Medium }
        }
    }

    // A chip: outlined pill with a label (session, keyboard layout, power).
    component Chip: Button {
        id: chip
        implicitHeight: 32 * root.u
        leftPadding: 14 * root.u
        rightPadding: 14 * root.u
        font { family: root.sans; pixelSize: 13 * root.u; weight: Font.Medium }
        contentItem: Text {
            text: chip.text
            color: chip.hovered ? root.text1 : root.text2
            font: chip.font
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: chip.hovered ? Qt.rgba(1, 0.94, 0.91, 0.12) : Qt.rgba(0.11, 0.055, 0.047, 0.5)
            border { width: 1; color: root.outline }
        }
    }

    // Bottom left: session and keyboard layout.
    Row {
        anchors { left: parent.left; bottom: parent.bottom; margins: 32 * root.u }
        spacing: 10 * root.u

        ComboBox {
            id: session
            model: sessionModel
            textRole: "name"
            currentIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
            visible: count > 1
            implicitWidth: Math.min(280 * root.u, sessionLabel.implicitWidth)
            implicitHeight: 32 * root.u
            font { family: root.sans; pixelSize: 13 * root.u; weight: Font.Medium }
            indicator: null
            background: Rectangle {
                radius: height / 2
                color: session.hovered || session.popup.visible ? Qt.rgba(1, 0.94, 0.91, 0.12) : Qt.rgba(0.11, 0.055, 0.047, 0.5)
                border { width: 1; color: root.outline }
            }
            contentItem: Text {
                id: sessionLabel
                leftPadding: 14 * root.u
                rightPadding: 14 * root.u
                text: session.displayText + "  ▾"
                color: session.hovered || session.popup.visible ? root.text1 : root.text2
                font: session.font
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            popup: Popup {
                y: -implicitHeight - 6 * root.u
                width: Math.max(session.width, 240 * root.u)
                implicitHeight: Math.min(contentItem.implicitHeight + 2 * padding, root.height * 0.5)
                padding: 6 * root.u
                contentItem: ListView {
                    clip: true
                    implicitHeight: contentHeight
                    spacing: 2 * root.u
                    model: session.popup.visible ? session.delegateModel : null
                    currentIndex: session.highlightedIndex
                    boundsBehavior: Flickable.StopAtBounds
                }
                background: Rectangle {
                    radius: 20 * root.u
                    color: Qt.rgba(0.11, 0.067, 0.043, 0.96)
                    border { width: 1; color: root.glassBorder }
                }
            }
            delegate: ItemDelegate {
                id: entry
                required property int index
                required property string name
                width: session.popup.width - 12 * root.u
                height: 36 * root.u
                highlighted: session.highlightedIndex === index
                contentItem: Text {
                    leftPadding: 6 * root.u
                    text: entry.name
                    color: root.text1
                    font: session.font
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: height / 2
                    color: session.currentIndex === entry.index ? root.primaryContainer
                         : entry.highlighted ? root.fill : "transparent"
                }
            }
        }
        Chip {
            visible: keyboard.layouts.length > 1
            text: visible ? keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase() : ""
            Accessible.name: "Keyboard layout"
            onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
        }
    }

    // Bottom right: power.
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 32 * root.u }
        spacing: 10 * root.u
        Chip { text: "Sleep"; visible: sddm.canSuspend; onClicked: sddm.suspend() }
        Chip { text: "Restart"; visible: sddm.canReboot; onClicked: sddm.reboot() }
        Chip { text: "Shut down"; visible: sddm.canPowerOff; onClicked: sddm.powerOff() }
    }

    // Photo credit, needed for NASA images; empty for our own.
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 * root.u }
        visible: text !== ""
        text: config.credit !== undefined ? config.credit : ""
        color: Qt.rgba(1, 0.96, 0.93, 0.4)
        font { family: root.sans; pixelSize: 10 * root.u }
    }

    Component.onCompleted: password.forceActiveFocus()
}
