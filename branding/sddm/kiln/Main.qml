// Kiln login screen for SDDM (Qt 6, Theme-API 2.0). The dimmed wallpaper, the time,
// and the password field; session and power in the bottom corners. One typeface,
// IBM Plex Sans (ttf-ibm-plex). Typing goes straight into the password.
// theme.conf (written by scripts/install-theme.sh) supplies the background and photo credit.
// Context objects from SDDM: sddm, userModel, sessionModel, keyboard, config.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#090807"

    readonly property color bone: "#f5f0e9"
    readonly property color muted: Qt.rgba(0.96, 0.94, 0.91, 0.6)
    readonly property color ember: "#e76b36"
    readonly property color amber: "#ff985f"
    // one unit = 1 px on a 1080p screen, scaled for others, never below 0.75
    readonly property real u: Math.max(0.75, Math.min(width / 1920, height / 1080))
    readonly property string sans: "IBM Plex Sans"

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
    // A plain overlay, not a shader effect: works with the software renderer SDDM uses without a GPU.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.035, 0.03, 0.027, 0.5)
    }
    MouseArea {
        anchors.fill: parent
        onClicked: password.forceActiveFocus()
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: 320 * root.u
        spacing: 0

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatTime(root.now, Qt.locale().timeFormat(Locale.ShortFormat))
            color: root.bone
            font { family: root.sans; pixelSize: 64 * root.u; weight: Font.Light }
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.locale().toString(root.now, "dddd d MMMM")
            color: root.muted
            font { family: root.sans; pixelSize: 15 * root.u }
        }

        // User: one at a time, arrows when there are several.
        RowLayout {
            Layout.topMargin: 56 * root.u
            Layout.bottomMargin: 12 * root.u
            Layout.fillWidth: true
            spacing: 8 * root.u
            Text {
                visible: userModel.count > 1
                text: "‹"
                color: prevArea.containsMouse ? root.bone : root.muted
                font { family: root.sans; pixelSize: 20 * root.u }
                MouseArea {
                    id: prevArea
                    anchors { fill: parent; margins: -8 * root.u }
                    hoverEnabled: true
                    onClicked: { users.currentIndex = (users.currentIndex - 1 + userModel.count) % userModel.count; password.forceActiveFocus() }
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
                Layout.preferredHeight: 26 * root.u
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
                        color: root.bone
                        elide: Text.ElideRight
                        font { family: root.sans; pixelSize: 17 * root.u; weight: Font.Medium }
                    }
                }
            }
            Text {
                visible: userModel.count > 1
                text: "›"
                color: nextArea.containsMouse ? root.bone : root.muted
                font { family: root.sans; pixelSize: 20 * root.u }
                MouseArea {
                    id: nextArea
                    anchors { fill: parent; margins: -8 * root.u }
                    hoverEnabled: true
                    onClicked: { users.currentIndex = (users.currentIndex + 1) % userModel.count; password.forceActiveFocus() }
                }
            }
        }

        TextField {
            id: password
            Layout.fillWidth: true
            Layout.preferredHeight: 44 * root.u
            echoMode: TextInput.Password
            leftPadding: 14 * root.u
            placeholderText: "Password"
            placeholderTextColor: root.muted
            color: root.bone
            selectionColor: root.ember
            selectedTextColor: root.bone
            font { family: root.sans; pixelSize: 15 * root.u }
            focus: true
            onAccepted: root.login()
            onTextEdited: root.message = ""
            background: Rectangle {
                radius: 8 * root.u
                color: Qt.rgba(0.035, 0.03, 0.027, password.activeFocus ? 0.7 : 0.55)
                border { width: 1 * root.u; color: Qt.rgba(0.96, 0.94, 0.91, password.activeFocus ? 0.3 : 0.12) }
            }
        }
        Text {
            Layout.topMargin: 12 * root.u
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.message !== "" ? root.message : (keyboard.capsLock ? "Caps Lock is on" : " ")
            color: root.amber
            font { family: root.sans; pixelSize: 13 * root.u }
        }
    }

    // Bottom left: session and keyboard layout.
    Row {
        anchors { left: parent.left; bottom: parent.bottom; margins: 32 * root.u }
        spacing: 24 * root.u

        ComboBox {
            id: session
            model: sessionModel
            textRole: "name"
            currentIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
            visible: count > 1
            implicitWidth: 240 * root.u
            implicitHeight: 28 * root.u
            font { family: root.sans; pixelSize: 13 * root.u }
            background: null
            indicator: null
            contentItem: Text {
                text: session.displayText + "  ▾"
                color: session.hovered || session.popup.visible ? root.bone : root.muted
                font: session.font
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }
            popup: Popup {
                y: -implicitHeight - 4 * root.u
                width: session.width
                implicitHeight: Math.min(contentItem.implicitHeight + 2 * padding, root.height * 0.5)
                padding: 4 * root.u
                contentItem: ListView {
                    clip: true
                    implicitHeight: contentHeight
                    model: session.popup.visible ? session.delegateModel : null
                    currentIndex: session.highlightedIndex
                    boundsBehavior: Flickable.StopAtBounds
                }
                background: Rectangle {
                    radius: 8 * root.u
                    color: Qt.rgba(0.09, 0.075, 0.066, 0.96)
                }
            }
            delegate: ItemDelegate {
                id: entry
                required property int index
                required property string name
                width: session.width - 8 * root.u
                height: 32 * root.u
                highlighted: session.highlightedIndex === index
                contentItem: Text {
                    text: entry.name
                    color: entry.highlighted || session.currentIndex === entry.index ? root.bone : root.muted
                    font: session.font
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 6 * root.u
                    color: entry.highlighted ? Qt.rgba(0.96, 0.94, 0.91, 0.08) : "transparent"
                }
            }
        }
        Text {
            visible: keyboard.layouts.length > 1
            height: session.implicitHeight
            verticalAlignment: Text.AlignVCenter
            text: visible ? keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase() : ""
            color: layoutArea.containsMouse ? root.bone : root.muted
            font { family: root.sans; pixelSize: 13 * root.u }
            MouseArea {
                id: layoutArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
            }
        }
    }

    // Bottom right: power.
    Row {
        anchors { right: parent.right; bottom: parent.bottom; margins: 32 * root.u }
        spacing: 24 * root.u
        Repeater {
            model: [
                { label: "Sleep", can: sddm.canSuspend },
                { label: "Restart", can: sddm.canReboot },
                { label: "Shut down", can: sddm.canPowerOff }
            ]
            delegate: Text {
                required property var modelData
                visible: modelData.can
                height: session.implicitHeight
                verticalAlignment: Text.AlignVCenter
                text: modelData.label
                color: powerArea.containsMouse ? root.bone : root.muted
                font { family: root.sans; pixelSize: 13 * root.u }
                MouseArea {
                    id: powerArea
                    anchors { fill: parent; margins: -6 * root.u }
                    hoverEnabled: true
                    onClicked: {
                        const l = parent.modelData.label
                        if (l === "Sleep") sddm.suspend()
                        else if (l === "Restart") sddm.reboot()
                        else sddm.powerOff()
                    }
                }
            }
        }
    }

    // Photo credit, needed for NASA images; empty for our own.
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 * root.u }
        visible: text !== ""
        text: config.credit !== undefined ? config.credit : ""
        color: Qt.rgba(0.96, 0.94, 0.91, 0.4)
        font { family: root.sans; pixelSize: 10 * root.u }
    }

    Component.onCompleted: password.forceActiveFocus()
}
