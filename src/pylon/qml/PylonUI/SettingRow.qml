import QtQuick
import Pylon

// Une ligne de réglage (voir Prefs) : libellé et ⓘ à gauche, commande à droite, calées sur la grille du design.
Item {
    id: root
    property var row: ({})
    property bool showcase: false
    property bool first: false
    signal browse(var row)
    readonly property var heights: ({ toggle: 32, button: 32, color: 32, volume: 78, eq: 490, slider: 32 })
    readonly property var value: showcase ? row.demo : row.get ? row.get() : row.key ? Settings.data[row.key] : undefined
    readonly property bool active: showcase ? !row.demoOff : row.on ? row.on() === true : true
    readonly property bool shown: showcase || (row.when ? row.when() === true : true)
    readonly property real gap: (first ? 0 : 10) + (row.pre || 0)
    readonly property bool block: row.t === "eq" || row.t === "folders"
    readonly property bool long: !!row.labels
    function put(v) {
        if (showcase || !active) return
        if (row.set) row.set(v); else if (row.engine) Fx.restart(row.key, v); else Settings.set(row.key, v)
        if (row.then) row.then(v)
    }
    visible: shown
    width: 784 * Theme.s
    height: shown ? gap * Theme.s + body.height : 0

    Item {
        id: body
        y: root.gap * Theme.s
        width: parent.width
        height: root.block ? control.height : root.long ? (root.row.tight ? 47 : 57) * Theme.s : (root.heights[root.row.t] || 36) * Theme.s
        opacity: root.active ? 1 : 0.31
        enabled: root.active
        PText { id: label; visible: !root.block; y: Math.round((parent.height - height) / 2); text: root.row.text || "" }
        PInfoTip { visible: !root.block && !!root.row.tip; text: root.row.tip || ""; x: label.width + 11 * Theme.s; y: Math.round((parent.height - height) / 2) }
        Loader {
            id: control
            anchors.right: parent.right
            y: root.row.t === "slider" ? (root.row.tight ? 0 : 4 * Theme.s) : (parent.height - height) / 2
            sourceComponent: ({ toggle: toggle, drop: drop, seg: seg, accent: accent, slider: slider, field: field, num: num, color: hue, file: file, button: button, volume: volume, eq: eq, folders: folders })[root.row.t] || null
            onLoaded: { if (item.hasOwnProperty("naming")) item.naming = root.row.text || ""
                      if (item.hasOwnProperty("help")) item.help = root.row.tip || "" }
        }
    }

    Component { id: toggle; PToggle { checked: root.value === true; onToggled: (v) => root.put(v) } }
    Component { id: seg; PSegmented { options: root.row.opts; value: root.value; onPicked: (v) => root.put(v) } }
    Component { id: accent; PSwatches { colors: root.showcase ? Theme.accents.slice(0, 9) : Theme.accents; onPicked: (v) => root.put(v) } }
    Component {
        id: drop
        PDropdown {
            id: dd
            options: root.showcase ? (root.row.demoText ? [[root.row.demo, root.row.demoText]] : root.row.opts) : root.row.list ? root.row.list() : root.row.opts
            value: root.value
            onPicked: (v) => root.put(v)
        }
    }
    Component {
        id: slider
        PSlider {
            width: 320 * Theme.s
            from: root.row.from; to: root.row.to; stepSize: root.row.step; ticks: root.row.ticks || 0; labels: root.row.labels || []
            underKnob: root.row.underKnob === true; labelInset: underKnob ? 2 : 0; labelY: root.row.tight ? 28 : ticks > 0 ? 34 : 30
            value: Number(root.value); defaultValue: root.row.dflt
            onMoved: (v) => root.put(v)
        }
    }
    Component {
        id: field
        ValueField { width: 320 * Theme.s; placeholder: root.row.hold || ""; holdPlain: root.row.plain === true; value: String(root.value || ""); secret: root.row.secret === true; onEdited: (t) => root.put(root.row.clean ? root.row.clean(t) : t) }
    }
    Component {
        id: num
        ValueField {
            width: 320 * Theme.s
            readonly property int dec: root.row.dec || 0
            value: root.showcase && root.value === "" ? "" : Number(root.value).toFixed(dec) + (root.row.unit || "")
            onEdited: (t) => { var v = parseFloat(t.replace(",", ".").replace("−", "-")); if (!isNaN(v)) root.put(Number(Math.max(root.row.min, Math.min(root.row.max, v)).toFixed(dec))) }
        }
    }
    Component {
        id: hue
        ValueField { width: 320 * Theme.s; height: 32 * Theme.s; value: String(root.value); swatch: value; bordered: false; swatchEnd: 5 * Theme.s
                     onEdited: (t) => { if (/^#?[0-9a-fA-F]{6}$/.test(t.trim())) root.put("#" + t.trim().replace("#", "").toUpperCase()) } }
    }
    Component {
        id: file
        Item {
            width: 320 * Theme.s; height: 36 * Theme.s
            ValueField { naming: root.row.text || ""; width: 210 * Theme.s; placeholder: root.showcase ? "" : root.row.hold || ""; value: String(root.value || ""); onEdited: (t) => root.put(t.trim()) }
            PButton { x: 220 * Theme.s; y: 2 * Theme.s; text: qsTr("Browse"); onClicked: root.browse(root.row) }
        }
    }
    Component {
        id: button
        PButton {
            id: push
            property bool done: false
            width: (root.row.wide ? 320 : 100) * Theme.s
            text: done && root.row.done ? root.row.done : root.row.label
            onClicked: if (root.row.act) root.row.act(() => { push.done = true; rest.restart() })
            Timer { id: rest; interval: 1500; onTriggered: push.done = false }
        }
    }
    // volume au lancement : le dernier, ou toujours le même
    Component {
        id: volume
        Rectangle {
            id: vol
            readonly property bool last: root.showcase || Settings.data.volumeMode === "last"
            width: 320 * Theme.s; height: 78 * Theme.s
            radius: Theme.radius; color: Theme.track
            component Choice: Rectangle {
                id: ch
                property bool current: false
                property string text: ""
                signal picked
                x: Theme.border; height: 36 * Theme.s; radius: Theme.radiusInner
                color: current ? Theme.accentDim : area.containsMouse ? Theme.controlHover : Theme.control
                activeFocusOnTab: true
                Keys.onSpacePressed: picked()
                Accessible.role: Accessible.RadioButton; Accessible.name: text; Accessible.checked: current
                PText { x: 12 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: ch.text; color: ch.current ? Theme.accentOnDim : Theme.textDim }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked() }
            }
            Choice { y: Theme.border; width: 316 * Theme.s; text: qsTr("Remember last volume"); current: vol.last; onPicked: Settings.set("volumeMode", "last") }
            Choice { y: 40 * Theme.s; width: 316 * Theme.s; text: qsTr("Always starts at:"); current: !vol.last; onPicked: Settings.set("volumeMode", "fixed") }
            Rectangle {
                x: 134 * Theme.s; y: 42 * Theme.s; width: 182 * Theme.s; height: 32 * Theme.s; radius: 3 * Theme.s; color: Theme.track
                ValueField {
                    naming: qsTr("Always starts at:"); anchors.fill: parent; bordered: false; inset: 12 * Theme.s
                    textColor: vol.last ? Theme.textFaint : Theme.text
                    value: root.showcase ? "200%" : Math.round(Settings.data.startVolume * 100) + "%"
                    onEditingChanged: if (editing) Settings.set("volumeMode", "fixed")
                    onEdited: (t) => { var v = parseFloat(t); if (!isNaN(v)) { Settings.set("startVolume", Math.max(0, Math.min(Settings.data.maxVolume, Math.round(v))) / 100) } }
                }
            }
        }
    }
    Component { id: eq; EqBoard { showcase: root.showcase } }
    // dossiers suivis par la bibliothèque
    Component {
        id: folders
        Column {
            id: fl
            property var list: Library.folders()
            width: 784 * Theme.s; spacing: 10 * Theme.s
            Connections { target: Library; function onChanged() { fl.list = Library.folders() } }
            PText { height: 24 * Theme.s; text: fl.list.length ? root.row.text : qsTr("No media folder yet. Add one from the library.") }
            PText { visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; color: Theme.textDim; text: root.row.tip || "" }      // ffmpeg absent
            Repeater {
                model: fl.list
                delegate: Item {
                    required property string modelData
                    width: fl.width; height: 32 * Theme.s
                    PText { width: parent.width - 120 * Theme.s; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle; text: parent.modelData; color: Theme.textDim }
                    PButton { anchors.right: parent.right; text: qsTr("Remove")
                              onClicked: { var p = parent.modelData; Prefs.careful(qsTr("Remove this folder from the library? Its files stay on your computer."), qsTr("Remove"), () => Library.removeFolder(p)) } }
                }
            }
        }
    }
}
