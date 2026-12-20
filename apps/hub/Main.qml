// Kiln Hub: apps, modules, kernels and updates, all through distroctl.
// Kirigami, so it looks and behaves like the rest of Plasma.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ApplicationWindow {
    id: win
    width: Kirigami.Units.gridUnit * 56
    height: Kirigami.Units.gridUnit * 38
    minimumWidth: Kirigami.Units.gridUnit * 34
    minimumHeight: Kirigami.Units.gridUnit * 24
    title: "Kiln Hub"

    property var modules: []
    property var apps: []
    property var kernels: []
    property var updates: null          // null: not checked yet
    property bool checking: false
    property date checkedAt
    property string pending: ""         // "<kind>:<id>" of the change in progress
    property string pendingLabel: ""
    property string log: ""
    property string error: ""           // shown as a banner on every page

    readonly property var pages: [appsPage, modulesPage, kernelsPage, updatesPage]

    function refresh(what) {
        if (what === "modules" || what === "all") runner.query("modules", ["module", "list"])
        if (what === "apps" || what === "all") runner.query("apps", ["app", "list"])
        if (what === "kernels" || what === "all") runner.query("kernels", ["kernel", "list"])
    }
    function checkUpdates() {
        checking = true
        runner.query("updates", ["update", "check"])
    }
    // One change at a time; the lists refresh when it ends.
    function change(kind, id, args, label) {
        log = ""
        error = ""
        pending = kind + ":" + id
        pendingLabel = label
        runner.change(kind, args)
    }
    function show(i) {
        pageStack.clear()
        pageStack.push(pages[i])
    }
    function bytes(n) {
        return n >= 1e9 ? (n / 1e9).toFixed(1) + " GB" : Math.max(1, Math.round(n / 1e6)) + " MB"
    }

    Component.onCompleted: {
        refresh("all")
        checkUpdates()
        show(initialTab)
    }

    Connections {
        target: runner
        function onOutput(line) { win.log += line + "\n" }
        function onFinished(tag, code, out, err) {
            if (tag === "plan") { planDialog.load(code, out, err); return }
            if (["modules", "apps", "kernels", "updates"].indexOf(tag) >= 0) {
                if (tag === "updates") { win.checking = false; win.checkedAt = new Date() }
                if (code !== 0) { win.error = err.trim() || ("distroctl exited with " + code); return }
                try {
                    const v = JSON.parse(out)
                    if (tag === "modules") win.modules = v
                    else if (tag === "apps") win.apps = v
                    else if (tag === "kernels") win.kernels = v
                    else win.updates = v
                } catch (e) { win.error = "Could not read distroctl output: " + e }
                return
            }
            // A change finished.
            const label = win.pendingLabel
            win.pending = ""
            if (code === 0) showPassiveNotification(label + ": done")
            else if (code === 126 || code === 127) showPassiveNotification("Cancelled")
            else win.error = label + " failed (exit " + code + ")."
            if (tag === "update") { win.updates = null; win.checkUpdates() }
            win.refresh(tag === "kernel" ? "kernels" : tag === "app" ? "apps" : "all")
        }
    }

    globalDrawer: Kirigami.GlobalDrawer {
        title: "Kiln Hub"
        titleIcon: "kiln"
        modal: false
        collapsible: true
        actions: [
            Kirigami.Action { text: "Apps"; icon.name: "applications-all"; checkable: true; checked: pageStack.currentItem === appsPage; onTriggered: win.show(0) },
            Kirigami.Action { text: "Modules"; icon.name: "preferences-plugin"; checkable: true; checked: pageStack.currentItem === modulesPage; onTriggered: win.show(1) },
            Kirigami.Action { text: "Kernels"; icon.name: "cpu"; checkable: true; checked: pageStack.currentItem === kernelsPage; onTriggered: win.show(2) },
            Kirigami.Action {
                text: win.updates && win.updates.length ? "Updates (" + win.updates.length + ")" : "Updates"
                icon.name: "system-software-update"
                checkable: true
                checked: pageStack.currentItem === updatesPage
                onTriggered: win.show(3)
            }
        ]
    }

    // Banners shared by every page: live session note and the last error.
    component Banners: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: runner.live
            type: Kirigami.MessageType.Information
            text: "You are running the live system. Changes are lost when it restarts; install Kiln to keep them."
        }
        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: win.error !== ""
            type: Kirigami.MessageType.Error
            text: win.error
            showCloseButton: true
            onVisibleChanged: if (!visible) win.error = ""
            actions: Kirigami.Action {
                text: "Show details"
                icon.name: "documentinfo"
                visible: win.log !== ""
                onTriggered: logDialog.open()
            }
        }
    }

    // Action button for a row: spinner while this row is changing.
    component RowAction: RowLayout {
        id: ra
        property string key
        property string text
        property bool primary: false
        property bool allowed: true
        signal clicked()
        QQC2.BusyIndicator {
            visible: win.pending === ra.key
            running: visible
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            Layout.preferredWidth: Layout.preferredHeight
        }
        QQC2.Button {
            visible: win.pending !== ra.key
            text: ra.text
            highlighted: ra.primary
            enabled: !runner.busy && ra.allowed
            onClicked: ra.clicked()
        }
    }

    Kirigami.ScrollablePage {
        id: appsPage
        visible: false
        title: "Apps"
        property string query: ""
        property string category: "All"
        readonly property var categories: {
            const c = ["All"]
            for (const a of win.apps) if (c.indexOf(a.category) < 0) c.push(a.category)
            return c
        }
        readonly property var shown: win.apps.filter(a =>
            (category === "All" || a.category === category) &&
            (query === "" || (a.name + " " + a.description).toLowerCase().indexOf(query.toLowerCase()) >= 0))

        header: ColumnLayout {
            spacing: Kirigami.Units.smallSpacing
            Banners { Layout.fillWidth: true; Layout.margins: Kirigami.Units.smallSpacing }
            Kirigami.SearchField {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                Layout.topMargin: Kirigami.Units.smallSpacing
                placeholderText: "Search apps"
                onTextChanged: appsPage.query = text
            }
            Flow {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.largeSpacing
                Layout.topMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: appsPage.categories
                    delegate: Kirigami.Chip {
                        required property string modelData
                        text: modelData
                        checkable: true
                        closable: false
                        checked: appsPage.category === modelData
                        onClicked: appsPage.category = modelData
                    }
                }
            }
        }

        Kirigami.CardsLayout {
            maximumColumns: 3
            Repeater {
                model: appsPage.shown
                delegate: Kirigami.AbstractCard {
                    required property var modelData
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        Kirigami.Icon {
                            source: modelData.id
                            fallback: "package-x-generic"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.large
                            Layout.preferredHeight: Kirigami.Units.iconSizes.large
                            Layout.alignment: Qt.AlignTop
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing
                            Kirigami.Heading { text: modelData.name; level: 4; Layout.fillWidth: true; elide: Text.ElideRight }
                            QQC2.Label {
                                text: modelData.description
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                opacity: 0.8
                                Layout.fillWidth: true
                            }
                            RowLayout {
                                Layout.topMargin: Kirigami.Units.smallSpacing
                                QQC2.Label {
                                    visible: modelData.installed
                                    text: "✓ Installed"
                                    color: Kirigami.Theme.positiveTextColor
                                }
                                Item { Layout.fillWidth: true }
                                RowAction {
                                    key: "app:" + modelData.id
                                    text: modelData.installed ? "Remove" : "Install"
                                    primary: !modelData.installed
                                    onClicked: win.change("app", modelData.id, ["app", modelData.installed ? "remove" : "install", modelData.id],
                                                          (modelData.installed ? "Removing " : "Installing ") + modelData.name)
                                }
                            }
                        }
                    }
                }
            }
        }
        Kirigami.PlaceholderMessage {
            parent: appsPage
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 4
            visible: win.apps.length > 0 && appsPage.shown.length === 0
            icon.name: "edit-find"
            text: "No apps match “" + appsPage.query + "”"
        }
    }

    Kirigami.ScrollablePage {
        id: modulesPage
        visible: false
        title: "Modules"
        header: ColumnLayout {
            Banners { Layout.fillWidth: true; Layout.margins: Kirigami.Units.smallSpacing }
            QQC2.Label {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.largeSpacing
                wrapMode: Text.Wrap
                opacity: 0.8
                text: "A module adds a whole feature: its packages, services and settings. Turning one off removes only what it installed."
            }
        }
        ListView {
            model: win.modules
            delegate: QQC2.ItemDelegate {
                id: mod
                required property var modelData
                width: ListView.view.width
                hoverEnabled: false
                down: false
                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Kirigami.Heading { text: mod.modelData.name; level: 4 }
                        QQC2.Label { text: mod.modelData.description; wrapMode: Text.Wrap; opacity: 0.8; Layout.fillWidth: true }
                    }
                    QQC2.BusyIndicator {
                        visible: win.pending === "module:" + mod.modelData.id
                        running: visible
                        Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        Layout.preferredWidth: Layout.preferredHeight
                    }
                    QQC2.Switch {
                        visible: win.pending !== "module:" + mod.modelData.id
                        checked: mod.modelData.enabled
                        enabled: !runner.busy
                        // Ask for a plan first; the switch only moves once the change succeeds.
                        onToggled: {
                            checked = Qt.binding(() => mod.modelData.enabled)
                            planDialog.ask(mod.modelData)
                        }
                    }
                }
            }
        }
    }

    Kirigami.ScrollablePage {
        id: kernelsPage
        visible: false
        title: "Kernels"
        readonly property var about: ({
            "linux": "The standard Arch Linux kernel.",
            "linux-kiln": "Kiln's performance build: compiled with Clang and ThinLTO for x86-64-v3 CPUs (2015 and newer).",
            "linux-lts": "Long-term support kernel. Changes slowly; the usual fallback if another kernel breaks.",
            "linux-zen": "Tuned for desktop responsiveness by the Zen kernel project.",
            "linux-hardened": "Extra security hardening. Some programs and games may not work."
        })
        readonly property int installedCount: win.kernels.filter(k => k.installed).length
        header: ColumnLayout {
            Banners { Layout.fillWidth: true; Layout.margins: Kirigami.Units.smallSpacing }
            Kirigami.InlineMessage {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.smallSpacing
                visible: win.kernels.length > 0 && kernelsPage.installedCount < 2
                type: Kirigami.MessageType.Warning
                text: "Only one kernel is installed. Install linux-lts as well, so there is something to boot if an update breaks it."
            }
        }
        ColumnLayout {
            spacing: Kirigami.Units.largeSpacing
            Repeater {
                model: win.kernels
                delegate: Kirigami.AbstractCard {
                    required property var modelData
                    Layout.fillWidth: true
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Kirigami.Units.smallSpacing
                            RowLayout {
                                Kirigami.Heading { text: modelData.name; level: 4 }
                                QQC2.Label {
                                    visible: modelData.running || modelData.installed
                                    text: modelData.running ? "Running · " + modelData.version : "Installed · " + modelData.version
                                    color: modelData.running ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                                }
                            }
                            QQC2.Label {
                                text: kernelsPage.about[modelData.name] || ""
                                wrapMode: Text.Wrap
                                opacity: 0.8
                                Layout.fillWidth: true
                            }
                            QQC2.Label {
                                visible: modelData.running
                                text: "In use now. Restart into another kernel to remove it."
                                font: Kirigami.Theme.smallFont
                                opacity: 0.7
                            }
                        }
                        RowAction {
                            key: "kernel:" + modelData.name
                            text: modelData.installed ? "Remove" : "Install"
                            primary: !modelData.installed
                            allowed: !modelData.running && !(modelData.installed && kernelsPage.installedCount < 2)
                            onClicked: win.change("kernel", modelData.name, ["kernel", modelData.installed ? "remove" : "install", modelData.name],
                                                  (modelData.installed ? "Removing " : "Installing ") + modelData.name)
                        }
                    }
                }
            }
        }
    }

    Kirigami.ScrollablePage {
        id: updatesPage
        visible: false
        title: "Updates"
        actions: [
            Kirigami.Action {
                text: "Check again"
                icon.name: "view-refresh"
                enabled: !win.checking && !runner.busy
                onTriggered: win.checkUpdates()
            },
            Kirigami.Action {
                text: "Update now"
                icon.name: "system-software-update"
                enabled: !runner.busy && win.updates !== null && win.updates.length > 0
                onTriggered: win.change("update", "system", ["update", "apply"], "Updating the system")
            }
        ]
        header: ColumnLayout {
            Banners { Layout.fillWidth: true; Layout.margins: Kirigami.Units.smallSpacing }
            QQC2.Label {
                Layout.margins: Kirigami.Units.largeSpacing
                visible: win.updates !== null && win.updates.length > 0
                text: win.updates ? win.updates.length + (win.updates.length === 1 ? " update" : " updates") + " available · checked " + Qt.formatTime(win.checkedAt) : ""
                opacity: 0.8
            }
        }
        ListView {
            model: win.updates || []
            delegate: QQC2.ItemDelegate {
                required property var modelData
                width: ListView.view.width
                hoverEnabled: false
                down: false
                contentItem: RowLayout {
                    QQC2.Label { text: modelData.name; Layout.fillWidth: true; elide: Text.ElideRight }
                    QQC2.Label { text: modelData.from; opacity: 0.6; font.family: "monospace" }
                    QQC2.Label { text: "→"; opacity: 0.6 }
                    QQC2.Label { text: modelData.to; font.family: "monospace" }
                }
            }
            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: win.checking || win.pending === "update:system" || (win.updates !== null && win.updates.length === 0)
                icon.name: win.updates !== null && !win.checking && win.pending === "" ? "checkmark" : "system-software-update"
                text: win.pending === "update:system" ? "Updating…" : win.checking ? "Checking for updates…" : "Your system is up to date"
                explanation: win.checking || win.pending !== "" ? "" : "Checked " + Qt.formatTime(win.checkedAt)
                QQC2.BusyIndicator {
                    Layout.alignment: Qt.AlignHCenter
                    visible: win.checking || win.pending === "update:system"
                    running: visible
                }
            }
        }
    }

    // Shows what enabling or disabling a module will do, from distroctl --dry-run,
    // before anything asks for a password.
    Kirigami.PromptDialog {
        id: planDialog
        objectName: "planDialog"
        preferredWidth: Kirigami.Units.gridUnit * 26
        property var target: null
        property bool enabling: true
        property var plan: null
        property string problem: ""
        title: target ? (enabling ? "Turn on " : "Turn off ") + target.name + "?" : ""
        standardButtons: Kirigami.Dialog.NoButton
        customFooterActions: [
            Kirigami.Action {
                text: planDialog.enabling ? "Turn on" : "Turn off"
                icon.name: planDialog.enabling ? "dialog-ok-apply" : "edit-delete"
                enabled: planDialog.plan !== null && planDialog.problem === ""
                onTriggered: {
                    const m = planDialog.target
                    planDialog.close()
                    win.change("module", m.id, ["module", planDialog.enabling ? "enable" : "disable", m.id],
                               (planDialog.enabling ? "Turning on " : "Turning off ") + m.name)
                }
            },
            Kirigami.Action { text: "Cancel"; icon.name: "dialog-cancel"; onTriggered: planDialog.close() }
        ]
        function ask(m) {
            target = m
            enabling = !m.enabled
            plan = null
            problem = ""
            runner.query("plan", ["--dry-run", "module", enabling ? "enable" : "disable", m.id])
            open()
        }
        function load(code, out, err) {
            if (code !== 0) { problem = err.trim() || ("distroctl exited with " + code); return }
            try { plan = JSON.parse(out) } catch (e) { problem = "Could not read distroctl output: " + e }
        }
        function list(a) { return a && a.length ? a.join(", ") : "" }

        ColumnLayout {
            spacing: Kirigami.Units.largeSpacing
            QQC2.BusyIndicator { visible: planDialog.plan === null && planDialog.problem === ""; running: visible; Layout.alignment: Qt.AlignHCenter }
            QQC2.Label { visible: planDialog.problem !== ""; text: planDialog.problem; color: Kirigami.Theme.negativeTextColor; wrapMode: Text.Wrap; Layout.fillWidth: true }
            Repeater {
                model: {
                    const p = planDialog.plan
                    if (!p) return []
                    const rows = []
                    if (planDialog.enabling) {
                        if (p.modules && p.modules.length > 1) rows.push(["Also turns on", planDialog.list(p.modules.filter(x => x !== planDialog.target.id))])
                        rows.push(["Installs", p.install && p.install.length ? planDialog.list(p.install) + " (" + win.bytes(p.installed_size_bytes) + ")" : "Nothing new"])
                        if (p.present && p.present.length) rows.push(["Already installed", planDialog.list(p.present)])
                    } else {
                        rows.push(["Removes", p.remove && p.remove.length ? planDialog.list(p.remove) : "Nothing"])
                        if (p.keep && p.keep.length) rows.push(["Keeps (still needed)", planDialog.list(p.keep)])
                    }
                    if (p.services && p.services.length) rows.push([planDialog.enabling ? "Starts services" : "Stops services", planDialog.list(p.services)])
                    return rows
                }
                delegate: ColumnLayout {
                    required property var modelData
                    spacing: 0
                    Layout.fillWidth: true
                    QQC2.Label { text: modelData[0]; font.bold: true }
                    QQC2.Label { text: modelData[1]; wrapMode: Text.Wrap; Layout.fillWidth: true; opacity: 0.85 }
                }
            }
            QQC2.Label {
                visible: planDialog.plan !== null
                text: "You will be asked for your password."
                font: Kirigami.Theme.smallFont
                opacity: 0.7
            }
        }
    }

    Kirigami.Dialog {
        id: logDialog
        title: "Details"
        preferredWidth: Kirigami.Units.gridUnit * 36
        preferredHeight: Kirigami.Units.gridUnit * 22
        standardButtons: Kirigami.Dialog.Close
        QQC2.TextArea {
            readOnly: true
            text: win.log
            font.family: "monospace"
            wrapMode: TextEdit.Wrap
        }
    }

    // While a change runs: what is happening, with the live output one click away.
    footer: QQC2.ToolBar {
        visible: win.pending !== ""
        contentItem: RowLayout {
            QQC2.BusyIndicator { running: parent.visible; Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium; Layout.preferredWidth: Layout.preferredHeight }
            QQC2.Label { text: win.pendingLabel + "…"; Layout.fillWidth: true; elide: Text.ElideRight }
            QQC2.Button { text: "Details"; flat: true; onClicked: logDialog.open() }
        }
    }
}
