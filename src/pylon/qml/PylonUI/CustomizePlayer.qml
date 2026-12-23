import QtQuick

// « Customize Player » : les barres du lecteur passent en mode édition, la boîte contient ce qu'on peut y ajouter.
// On prend un élément (dans la boîte ou dans une barre) et on le lâche dans une barre, ou dans la boîte pour l'enlever.
Item {
    id: root
    property BarInfo info
    property var rows: []                     // les BarRow où l'on peut déposer
    property bool showcase: false             // planche de comparaison : toute la palette du design
    signal saved(var layout)                  // null = disposition de départ
    signal closed

    readonly property bool changed: info.draft !== null && !info.same(info.tidy(info.draft), info.layout)
    function start() { info.draft = info.copy(info.layout); forceActiveFocus() }
    function cancelAll() { cancel(); info.draft = null; closed() }
    function save() {
        if (!changed) return
        var l = info.tidy(info.draft)
        info.draft = null
        saved(info.same(l, info.standard) ? null : l); closed()
    }

    // --- glisser-déposer ---
    property string held: ""                  // élément en main
    property var from: null                   // { row, index }, ou rien s'il vient de la boîte
    property point at
    property point origin
    property bool moving: false
    property var target: null                 // { row, k } sous la souris
    readonly property bool overBox: moving && box.contains(box.mapFromItem(null, at.x, at.y))
    function lifted(row, index) { return moving && from !== null && from.row === row && from.index === index }
    function grab(id, where, p) { held = id; from = where; at = p; origin = p; moving = false; target = null; forceActiveFocus() }
    function drag(p) {
        if (held === "") return
        at = p
        if (!moving && Math.abs(p.x - origin.x) + Math.abs(p.y - origin.y) > 4) moving = true
        target = null
        if (!moving || overBox) return
        for (var r of rows) {
            var q = r.mapFromItem(null, p.x, p.y)
            if (r.contains(q) && info.accepts(r.name, held)) target = { row: r, k: r.rankAt(q.x / Theme.s) }
        }
    }
    function drop() {
        if (moving && held !== "") {
            if (target) info.draft = info.moved(info.draft, held, from, target.row.name, target.k)
            else if (overBox && from) info.draft = info.without(info.draft, from.row, from.index)
        }
        cancel()
    }
    function cancel() { held = ""; from = null; moving = false; target = null }

    // --- au clavier ---
    function aim(row, i) { aimed = { row: row, i: i }; aimTimer.restart() }
    property var aimed: null
    Timer { id: aimTimer; interval: 30; onTriggered: { var r = root.rows.find(r => r.name === root.aimed.row), c = r ? r.cellAt(Math.max(0, Math.min(r.items.length - 1, root.aimed.i))) : null
                                                       if (c) Focus.go(c.zone); else root.forceActiveFocus() } }
    function shift(row, i, d) {
        var to = i + d
        if (to < 0 || to >= info.draft[row].length) return
        info.draft = info.moved(info.draft, info.draft[row][i], { row: row, index: i }, row, d > 0 ? i + 2 : i - 1); aim(row, to)
    }
    function hop(row, i, d) {
        var names = ["top", "upper", "lower"], id = info.draft[row][i], k = names.indexOf(row) + d
        while (k >= 0 && k < 3 && !info.accepts(names[k], id)) k += d
        if (k < 0 || k > 2) return
        var at = Math.min(i, info.draft[names[k]].length)
        info.draft = info.moved(info.draft, id, { row: row, index: i }, names[k], at)
        aim(names[k], info.isGap(id) ? at : info.draft[names[k]].indexOf(id))
    }
    function putAway(row, i) { info.draft = info.without(info.draft, row, i); aim(row, i) }
    function take(id) { info.draft = info.moved(info.draft, id, null, "lower", info.draft.lower.length); aim("lower", info.isGap(id) ? info.draft.lower.length - 1 : info.draft.lower.indexOf(id)) }

    Keys.onEscapePressed: if (held !== "") cancel(); else cancelAll()
    Keys.onReturnPressed: save()
    Keys.onEnterPressed: save()

    // endroit où l'élément se placera
    Rectangle {
        visible: root.target !== null
        readonly property point p: root.target ? root.target.row.mapToItem(root, root.target.row.edgeAt(root.target.k) * Theme.s, (root.target.row.cy - 16) * Theme.s) : Qt.point(0, 0)
        x: p.x - width / 2; y: p.y; width: 2 * Theme.s; height: 32 * Theme.s
        color: Theme.accent
    }

    Rectangle {
        id: box
        width: 1048 * Theme.s; height: 654 * Theme.s
        x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2 - 23 * Theme.s * Math.min(1, scale))
        scale: Math.min(1, (parent.width - 20 * Theme.s) / width, (parent.height - 170 * Theme.s) / height)
        radius: 12 * Theme.s
        color: Theme.panelBg
        Shadow { radius: parent.radius }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: (w) => w.accepted = true }

        Rectangle { width: parent.width; height: 93 * Theme.s; color: Theme.header; topLeftRadius: parent.radius; topRightRadius: parent.radius }
        PText { x: 19 * Theme.s; y: Math.round(24 * Theme.s - height / 2); text: qsTr("Customize Player") }
        PText { x: 19 * Theme.s; y: Math.round(68 * Theme.s - height / 2); color: Theme.textDim
                text: qsTr("Drag items around and out of the box below to re-order them. Drag items into the box to remove them from the player.") }
        BarButton { cx: 1023; cy: 25; name: "close"; label: qsTr("Close"); onClicked: root.cancelAll() }

        Flickable {
            id: flick
            y: 93 * Theme.s; width: parent.width; height: 490 * Theme.s
            clip: contentHeight > height
            interactive: false
            contentHeight: grid.height + 60 * Theme.s
            boundsBehavior: Flickable.StopAtBounds
            WheelHandler { onWheel: (w) => flick.contentY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), flick.contentY - w.angleDelta.y / 2)) }
            Column {
                id: grid
                readonly property bool roams: true
                x: 22 * Theme.s; y: 34 * Theme.s
                readonly property var all: root.info ? root.info.palette(root.info.shown, root.showcase) : []
                Repeater {
                    model: Math.ceil(grid.all.length / 9)
                    Item {
                        id: band
                        required property int index
                        readonly property var ids: grid.all.slice(index * 9, index * 9 + 9)
                        width: 990 * Theme.s
                        height: (ids.some(i => root.info.small.indexOf(i) < 0) ? 120 : 116) * Theme.s
                        Repeater {
                            model: band.ids
                            Item {
                                id: tile
                                required property string modelData
                                required property int index
                                readonly property bool small: root.info.small.indexOf(modelData) >= 0
                                readonly property real w: root.info.isGap(modelData) ? 24 : small ? 28 : 30
                                readonly property real h: small ? 29 : 33
                                x: 110 * index * Theme.s; width: 110 * Theme.s; height: 100 * Theme.s
                                activeFocusOnTab: !root.showcase
                                Keys.onPressed: (e) => { var n = Focus.isArrow(e.key) ? Focus.neighbour(tile, e.key) : null
                                                         if (n) Focus.go(n); else if (Focus.isPress(e.key)) root.take(modelData); else return
                                                         e.accepted = true }
                                Accessible.role: Accessible.Button
                                Accessible.focusable: true
                                Accessible.name: root.info.defs[modelData][1]
                                PartFace { id: face; info: root.info; ident: tile.modelData; x: Math.round((55 - tile.w / 2) * Theme.s); width: tile.w * Theme.s; height: tile.h * Theme.s
                                           hot: grip.containsMouse; opacity: root.moving && root.from === null && root.held === tile.modelData ? 0.35 : 1 }
                                PText {
                                    x: 12 * Theme.s; y: Math.round((tile.h + 15) * Theme.s); width: 86 * Theme.s
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignTop; wrapMode: Text.WordWrap
                                    text: root.info.defs[tile.modelData][1].replace(/ (\d)/, "\n$1")      // le nombre passe à la ligne, comme dans le design
                                }
                                MouseArea {
                                    id: grip
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    enabled: !root.showcase
                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    onPressed: (m) => root.grab(tile.modelData, null, mapToItem(null, m.x, m.y))
                                    onPositionChanged: (m) => { if (pressed) root.drag(mapToItem(null, m.x, m.y)) }
                                    onReleased: root.drop()
                                    onCanceled: root.cancel()
                                }
                            }
                        }
                    }
                }
            }
        }
        PButton { x: 20 * Theme.s; y: 603 * Theme.s; text: qsTr("Cancel"); fill: Theme.windowBg; onClicked: root.cancelAll() }
        PButton { x: parent.width - width - 20 * Theme.s; y: 603 * Theme.s; kind: "save"; enabled: root.changed; text: qsTr("Save"); onClicked: root.save() }
    }

    // ce qu'on tient, sous la souris
    PartFace {
        visible: root.moving && root.held !== ""
        info: root.info; ident: root.held !== "" ? root.held : "spacer"
        width: 30 * Theme.s; height: 33 * Theme.s
        readonly property point p: root.mapFromItem(null, root.at.x, root.at.y)
        x: p.x - width / 2; y: p.y - height / 2
        backed: true
    }
}
