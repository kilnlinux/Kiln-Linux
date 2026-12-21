// Kiln login screen for SDDM (Qt 6, Theme-API 2.0). A big clock over the blurred
// wallpaper; any key, click or mouse movement brings up the login, and typing
// goes straight into the password. Colours and type follow the Kiln website.
// theme.conf (written by scripts/install-theme.sh) supplies the background,
// logo, product name and photo credit.
// Context objects from SDDM: sddm, userModel, sessionModel, keyboard, config.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects
import QtQuick.Layouts

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: obsidian

    readonly property color obsidian: "#090807"
    readonly property color basalt: "#211b18"
    readonly property color bone: "#f5f0e9"
    readonly property color muted: "#a79a91"
    readonly property color ember: "#e76b36"
    readonly property color amber: "#ff985f"
    readonly property color line: Qt.rgba(0.96, 0.94, 0.91, 0.14)
    // one unit = 1 px on a 1080p screen, scaled for others, never below 0.75
    readonly property real u: Math.max(0.75, Math.min(width / 1920, height / 1080))
    readonly property string mono: "IBM Plex Mono"

    property string message: ""
    property date now: new Date()
    // false: clock only. true: login, session and power controls shown.
    property bool revealed: false
    function wake() { revealed = true; idle.restart() }

    // Back to the clock after 30 s without input, unless a password is typed.
    Timer {
        id: idle
        interval: 30000
        onTriggered: if (password.text === "" && root.message === "") root.revealed = false
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        // Qt Quick sends synthetic moves when items animate: wake only on real movement.
        property point last: Qt.point(-1, -1)
        onPositionChanged: (m) => {
            if (last.x >= 0 && Math.abs(m.x - last.x) + Math.abs(m.y - last.y) > 4) root.wake()
            last = Qt.point(m.x, m.y)
        }
        onClicked: { root.wake(); password.forceActiveFocus() }
    }

    FontLoader { id: display; source: "fonts/sora.woff2" }
    FontLoader { id: body; source: "fonts/instrument-sans.woff2" }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.message = "That password didn't work. Try again."
            root.wake()
            password.text = ""
            password.forceActiveFocus()
        }
        function onLoginSucceeded() { root.message = "" }
    }

    function login() {
        if (users.currentItem)
            sddm.login(users.currentItem.userName, password.text, session.currentIndex)
    }

    // Wallpaper, blurred and dimmed; a little more once the login is up.
    Image {
        id: wallpaper
        anchors.fill: parent
        source: config.background
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: 1.0
        brightness: root.revealed ? -0.55 : -0.45
        saturation: -0.25
        Behavior on brightness { NumberAnimation { duration: 400 } }
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.035, 0.03, 0.027, 0.5) }
            GradientStop { position: 0.3; color: "transparent" }
            GradientStop { position: 0.7; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(0.035, 0.03, 0.027, 0.6) }
        }
    }

    // Date and clock, centred; they rise to make room for the login.
    Column {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: (root.height - height) / 2 - (root.revealed ? 170 * root.u : 40 * root.u)
        scale: root.revealed ? 0.72 : 1
        transformOrigin: Item.Top
        spacing: -10 * root.u
        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.locale().toString(root.now, "dddd d MMMM")
            color: Qt.rgba(0.96, 0.94, 0.91, 0.78)
            font { family: body.font.family; pixelSize: 20 * root.u; weight: Font.Medium }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
            color: Qt.rgba(0.96, 0.94, 0.91, 0.52)
            font { family: display.font.family; pixelSize: 300 * root.u; weight: Font.Bold; letterSpacing: -8 * root.u
                   variableAxes: { "wght": 700 } }   // Sora is variable: weight alone picks its default
        }
    }

    // Top bar: logo and product name, host name.
    Row {
        opacity: root.revealed ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
        anchors { left: parent.left; top: parent.top; margins: 56 * root.u }
        spacing: 14 * root.u
        Image {
            source: config.logo
            height: 30 * root.u
            width: height
            sourceSize: Qt.size(width * 2, height * 2)
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            text: config.productName
            color: root.bone
            font { family: display.font.family; pixelSize: 22 * root.u; weight: Font.DemiBold }
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    Text {
        opacity: root.revealed ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 300 } }
        anchors { right: parent.right; top: parent.top; margins: 56 * root.u }
        text: sddm.hostName.toUpperCase()
        color: root.muted
        font { family: root.mono; pixelSize: 13 * root.u; letterSpacing: 2 * root.u }
    }

    // Login, centred under the clock.
    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height / 2 + (root.revealed ? 40 * root.u : 80 * root.u)
        width: 380 * root.u
        spacing: 0
        opacity: root.revealed ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 350 } }
        Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

        // User: one at a time, arrows when there are several.
        RowLayout {
            spacing: 14 * root.u
            Layout.bottomMargin: 18 * root.u
            Rectangle {
                Layout.preferredWidth: 46 * root.u
                Layout.preferredHeight: 46 * root.u
                radius: width / 2
                color: root.basalt
                border { color: root.ember; width: 1.5 * root.u }
                Text {
                    anchors.centerIn: parent
                    text: users.currentItem ? users.currentItem.shownName.charAt(0).toUpperCase() : ""
                    color: root.bone
                    font { family: display.font.family; pixelSize: 19 * root.u; weight: Font.DemiBold }
                }
            }
            ListView {
                id: users
                model: userModel
                currentIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
                orientation: ListView.Horizontal
                interactive: false
                clip: true
                Layout.fillWidth: true
                Layout.preferredHeight: 46 * root.u
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: 0
                delegate: Item {
                    required property string name
                    required property string realName
                    readonly property string userName: name
                    readonly property string shownName: realName !== "" ? realName : name
                    width: users.width
                    height: users.height
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.shownName
                        color: root.bone
                        elide: Text.ElideRight
                        width: parent.width
                        font { family: body.font.family; pixelSize: 21 * root.u; weight: Font.Medium }
                    }
                }
            }
            Repeater {
                model: userModel.count > 1 ? [-1, 1] : []
                delegate: Text {
                    required property int modelData
                    text: modelData < 0 ? "‹" : "›"
                    color: switchArea.containsMouse ? root.ember : root.muted
                    font { family: body.font.family; pixelSize: 28 * root.u }
                    MouseArea {
                        id: switchArea
                        anchors.fill: parent
                        anchors.margins: -8 * root.u
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            users.currentIndex = (users.currentIndex + parent.modelData + userModel.count) % userModel.count
                            password.forceActiveFocus()
                        }
                    }
                }
            }
        }

        // Password, with the submit button inside the field.
        TextField {
            id: password
            Layout.fillWidth: true
            Layout.preferredHeight: 54 * root.u
            echoMode: TextInput.Password
            placeholderText: "Password"
            placeholderTextColor: root.muted
            color: root.bone
            selectionColor: root.ember
            selectedTextColor: root.bone
            font { family: body.font.family; pixelSize: 17 * root.u }
            leftPadding: 18 * root.u
            rightPadding: 62 * root.u
            focus: true
            // Any key wakes the login; the key itself still types.
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) {
                    text = ""; root.message = ""; root.revealed = false; event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (root.revealed) root.login(); else root.wake()   // never submit unseen
                    event.accepted = true
                } else root.wake()
            }
            background: Rectangle {
                radius: 12 * root.u
                color: Qt.rgba(0.96, 0.94, 0.91, 0.07)
                border { width: 1 * root.u; color: password.activeFocus ? root.ember : root.line }
            }
            Rectangle {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 7 * root.u }
                width: 40 * root.u
                height: width
                radius: 9 * root.u
                color: goArea.containsMouse ? root.amber : root.ember
                Text {
                    anchors.centerIn: parent
                    text: "→"
                    color: root.obsidian
                    font { family: body.font.family; pixelSize: 20 * root.u; weight: Font.DemiBold }
                }
                MouseArea {
                    id: goArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.login()
                }
            }
        }
        Text {
            Layout.topMargin: 14 * root.u
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: root.message !== "" ? root.message : (keyboard.capsLock ? "Caps Lock is on." : " ")
            color: root.amber
            font { family: root.mono; pixelSize: 13 * root.u }
        }
    }

    // Bottom bar: session and keyboard layout on the left, power on the right.
    RowLayout {
        opacity: root.revealed ? 1 : 0
        enabled: root.revealed
        Behavior on opacity { NumberAnimation { duration: 300 } }
        anchors { left: parent.left; bottom: parent.bottom; margins: 48 * root.u; leftMargin: 112 * root.u }
        spacing: 28 * root.u

        ComboBox {
            id: session
            model: sessionModel
            textRole: "name"
            currentIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
            visible: count > 1
            implicitWidth: 300 * root.u
            implicitHeight: 38 * root.u
            font { family: root.mono; pixelSize: 13 * root.u }
            palette { text: root.bone; buttonText: root.bone; base: root.basalt; window: root.basalt
                      button: root.basalt; highlight: root.ember; highlightedText: root.obsidian; light: root.basalt; mid: root.line }
            background: Rectangle {
                radius: 8 * root.u
                color: session.hovered ? Qt.rgba(0.96, 0.94, 0.91, 0.06) : "transparent"
                border { width: 1 * root.u; color: root.line }
            }
            contentItem: Text {
                leftPadding: 14 * root.u
                rightPadding: 28 * root.u
                text: "SESSION  " + session.displayText
                color: root.bone
                font: session.font
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            indicator: Text {
                x: session.width - width - 12 * root.u
                anchors.verticalCenter: parent.verticalCenter
                text: "▾"
                color: root.muted
                font: session.font
            }
            // The session list: opens upward from the bottom bar, same glass as the field.
            popup: Popup {
                y: -implicitHeight - 6 * root.u
                width: session.width
                implicitHeight: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, root.height * 0.5)
                padding: 6 * root.u
                contentItem: ListView {
                    clip: true
                    implicitHeight: contentHeight
                    model: session.popup.visible ? session.delegateModel : null
                    currentIndex: session.highlightedIndex
                    boundsBehavior: Flickable.StopAtBounds
                }
                background: Rectangle {
                    radius: 10 * root.u
                    color: Qt.rgba(0.09, 0.075, 0.066, 0.96)
                    border { width: 1 * root.u; color: root.line }
                }
            }
            delegate: ItemDelegate {
                id: entry
                required property int index
                required property string name
                width: session.width - 12 * root.u
                height: 36 * root.u
                highlighted: session.highlightedIndex === index
                contentItem: Text {
                    leftPadding: 8 * root.u
                    text: entry.name
                    color: entry.highlighted || session.currentIndex === entry.index ? root.bone : root.muted
                    font: session.font
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 7 * root.u
                    color: entry.highlighted ? Qt.rgba(0.96, 0.94, 0.91, 0.08) : "transparent"
                    Rectangle {
                        visible: session.currentIndex === entry.index
                        width: 2 * root.u; height: parent.height * 0.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.ember
                    }
                }
            }
        }
        Text {
            visible: keyboard.layouts.length > 1
            text: visible ? "KEYBOARD  " + keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase() : ""
            color: root.muted
            font { family: root.mono; pixelSize: 13 * root.u; letterSpacing: 1 * root.u }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
            }
        }
    }

    Row {
        opacity: root.revealed ? 1 : 0
        enabled: root.revealed
        Behavior on opacity { NumberAnimation { duration: 300 } }
        anchors { right: parent.right; bottom: parent.bottom; margins: 48 * root.u; rightMargin: 56 * root.u }
        spacing: 30 * root.u
        Repeater {
            model: [
                { label: "SLEEP", can: sddm.canSuspend },
                { label: "RESTART", can: sddm.canReboot },
                { label: "SHUT DOWN", can: sddm.canPowerOff }
            ]
            delegate: Text {
                required property var modelData
                visible: modelData.can
                text: modelData.label
                color: powerArea.containsMouse ? root.ember : root.muted
                font { family: root.mono; pixelSize: 13 * root.u; letterSpacing: 2 * root.u }
                MouseArea {
                    id: powerArea
                    anchors.fill: parent
                    anchors.margins: -8 * root.u
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const l = parent.modelData.label
                        if (l === "SLEEP") sddm.suspend()
                        else if (l === "RESTART") sddm.reboot()
                        else sddm.powerOff()
                    }
                }
            }
        }
    }

    Text {
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 56 * root.u; bottomMargin: 22 * root.u }
        visible: config.credit !== undefined && config.credit !== ""
        text: config.credit !== undefined ? config.credit : ""
        color: Qt.rgba(0.65, 0.6, 0.57, 0.7)
        font { family: root.mono; pixelSize: 10 * root.u; letterSpacing: 1 * root.u }
    }

    Component.onCompleted: password.forceActiveFocus()
}
