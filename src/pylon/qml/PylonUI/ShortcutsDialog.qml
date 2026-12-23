import QtQuick
import Pylon

// « Keyboard Shortcuts » : une ligne par action, touche normale et touche globale. Clic sur une touche, puis la nouvelle ; Suppr l'efface, Échap annule.
PDialog {
    id: root
    property var keys: ({})
    property var globals: ({})
    property string search: ""
    property string field: "all"
    property string editing: ""                 // « hot:play » ou « global:play »
    property string refused: ""

    title: qsTr("Keyboard Shortcuts")
    height: Math.min(800 * Theme.s, parent ? parent.height : 10000)
    headHeight: 96 * Theme.s
    readonly property bool changed: JSON.stringify([keys, globals]) !== JSON.stringify([Hotkeys.merged(Hotkeys.custom), cleanGlobals(Hotkeys.globals)])
    readonly property var clashRow: Hotkeys.rows.find(r => Hotkeys.clash(keys, r.id) || Hotkeys.clashGlobal(globals, r.id)) || null
    canSave: changed && !clashRow
    onAboutToShow: { keys = Hotkeys.merged(Hotkeys.custom); globals = cleanGlobals(Hotkeys.globals); search = ""; find.text = ""; field = "all"; editing = ""; refused = ""; list.positionViewAtBeginning() }
    onSaved: {
        var h = {}
        for (var r of Hotkeys.rows) if (keys[r.id] !== r.key) h[r.id] = keys[r.id]
        Settings.set("hotkeys", h); Settings.set("globalHotkeys", globals)
    }
    function cleanGlobals(g) { var o = {}; for (var r of Hotkeys.rows) if (g[r.id]) o[r.id] = g[r.id]; return o }
    function put(what, seq) {
        var i = what.indexOf(":"), glob = what.slice(0, i) === "global", id = what.slice(i + 1)
        editing = ""; refused = ""
        if (glob && seq !== "" && !GlobalKeys.usable(seq)) { refused = qsTr("A global hotkey needs Ctrl or Alt, or a function key"); return }
        var o = Object.assign({}, glob ? globals : keys)
        if (glob && seq === "") delete o[id]; else o[id] = seq
        if (glob) globals = cleanGlobals(o); else keys = o
    }
    function found(r) {
        var q = search.trim().toLowerCase(), has = (t) => t.toLowerCase().indexOf(q) >= 0
        return q === "" || (field === "all" || field === "action") && has(r.text) || (field === "all" || field === "hot") && has(Hotkeys.label(keys[r.id]))
            || (field === "all" || field === "global") && has(Hotkeys.label(globals[r.id]))
    }
    readonly property var lines: {
        var out = []
        for (var g of Hotkeys.groups) {
            var l = g.rows.filter(found)
            if (l.length) out.push({ head: g.title, first: out.length === 0 })
            l.forEach(r => out.push({ row: r }))
        }
        return out
    }

    PTextField {
        id: find
        x: 9 * Theme.s; y: 53 * Theme.s; width: 820 * Theme.s; height: 34 * Theme.s; radius: Theme.radiusInner
        bordered: false; fill: Theme.field; icon: "search"; iconColor: Theme.ico; inset: 42 * Theme.s
        placeholder: qsTr("Search Keyboard Shortcuts...")
        onTextChanged: { root.search = text; root.refused = "" }
    }
    PDropdown {
        x: 839 * Theme.s; y: 53 * Theme.s; width: 200 * Theme.s; height: 34 * Theme.s
        flat: true
        options: [["all", qsTr("All Fields")], ["action", qsTr("Action")], ["hot", qsTr("Hotkey")], ["global", qsTr("Global Hotkey")]]
        value: root.field
        onPicked: (v) => root.field = v
    }
    component Head: PText { y: Math.round(128 * Theme.s - height / 2); color: Theme.textDim }
    Head { x: 20 * Theme.s; text: qsTr("Action") }
    Head { x: 531 * Theme.s - width / 2; text: qsTr("Hotkey") }
    Head { x: 886 * Theme.s - width / 2; text: qsTr("Global Hotkey") }
    Rectangle { x: 20 * Theme.s; y: 160 * Theme.s; width: 1008 * Theme.s; height: 2 * Theme.s; color: Theme.dialogRule }

    component KeyBox: Rectangle {
        id: box
        property string what: ""                // hot ou global, puis l'action
        property string seq: ""
        property bool clash: false
        readonly property bool on: root.editing === what
        width: 270 * Theme.s; height: 33 * Theme.s
        radius: Theme.radiusInner
        color: Theme.track
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        property string naming: ""
        Accessible.name: naming + ", " + Hotkeys.label(seq)
        Accessible.focusable: true
        Accessible.onPressAction: start()
        function start() { root.refused = ""; root.editing = what; forceActiveFocus() }
        onActiveFocusChanged: if (!activeFocus && on) root.editing = ""
        Keys.onShortcutOverride: (e) => e.accepted = on
        Keys.onPressed: (e) => {
            if (!on) { if (e.key === Qt.Key_Return || e.key === Qt.Key_Space) { start(); e.accepted = true } return }
            e.accepted = true
            if (e.isAutoRepeat) return
            if (e.key === Qt.Key_Escape && what !== "hot:escape") { root.editing = ""; return }
            if (e.key === Qt.Key_Delete && e.modifiers === Qt.NoModifier) { root.put(what, ""); return }
            var s = GlobalKeys.sequence(e.key, e.modifiers)
            if (s !== "") root.put(what, s)
        }
        Rectangle { visible: box.on; anchors.fill: parent; radius: parent.radius; color: "transparent"; border.width: Math.max(1, Theme.s); border.color: Theme.accent }
        PText {
            anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: -0.5 * Theme.s
            y: Math.round(parent.height / 2 - height / 2 - Theme.s)
            text: box.on ? qsTr("Press a key, Del clears") : Hotkeys.label(box.seq)
            color: box.on ? Theme.textDim : box.clash ? Theme.accent : Theme.title
            font.family: box.on ? "Inter" : Theme.monoFamily; font.pixelSize: box.on ? Theme.fontBase : Theme.fontMono
        }
        SvgIcon { name: "edit"; color: area.containsMouse ? Theme.icoHover : Theme.textFaint; anchors.right: parent.right; anchors.rightMargin: 5 * Theme.s; y: 4 * Theme.s }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: box.start() }
    }

    ListView {
        id: list
        x: 0; y: 162 * Theme.s; width: 1048 * Theme.s; height: root.height - y - 72 * Theme.s
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        reuseItems: false
        cacheBuffer: 4000
        model: root.lines
        delegate: Item {
            id: line
            required property var modelData
            readonly property bool head: modelData.head !== undefined
            readonly property string act: head ? "" : modelData.row.id
            width: list.width
            height: (!head ? 47 : modelData.first ? 67 : 79) * Theme.s        // 79 : avec le trait entre deux rubriques
            Rectangle { visible: line.head && !line.modelData.first; x: 20 * Theme.s; y: 10 * Theme.s; width: 1008 * Theme.s; height: 2 * Theme.s; color: Theme.dialogRule }
            PText {
                visible: line.head
                x: 20 * Theme.s; y: Math.round((line.modelData.first ? 32.4 : 44.4) * Theme.s - height / 2)
                text: line.modelData.head || ""; font.pixelSize: Theme.fontTitle; color: Theme.heading
            }
            PText {
                visible: !line.head
                x: 20 * Theme.s; width: 360 * Theme.s; elide: Text.ElideRight
                y: Math.round(16 * Theme.s - height / 2)
                text: line.head ? "" : line.modelData.row.text; color: Theme.title
            }
            KeyBox { visible: !line.head; naming: line.head ? "" : line.modelData.row.text; x: 399 * Theme.s; what: "hot:" + line.act; seq: root.keys[line.act] || ""; clash: !line.head && !!Hotkeys.clash(root.keys, line.act) }
            KeyBox { visible: !line.head; naming: line.head ? "" : line.modelData.row.text + ", " + qsTr("Global Hotkey"); x: 758 * Theme.s; what: "global:" + line.act; seq: root.globals[line.act] || ""; clash: !line.head && !!Hotkeys.clashGlobal(root.globals, line.act) }
        }
    }
    // touche en double, ou refusée
    PText {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 20 * Theme.s
        height: 32 * Theme.s
        color: Theme.accent
        text: {
            if (root.refused !== "") return root.refused
            var r = root.clashRow
            if (!r) return ""
            var o = Hotkeys.clash(root.keys, r.id), k = o ? root.keys[r.id] : root.globals[r.id]
            return qsTr("“%1” is used twice: %2, %3").arg(Hotkeys.label(k)).arg(r.text).arg((o || Hotkeys.clashGlobal(root.globals, r.id)).text)
        }
    }
}
