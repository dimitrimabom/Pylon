import QtQuick
import Pylon

// Contenu des onglets Queue, Bookmarks et Chapters.
Item {
    id: root
    property string kind: "queue"
    property var items: []                 // file : [chemin, nom, en cours, s] ; signets : [id, s, nom] ; chapitres : [nom, s]
    property bool repeatOn: false
    property bool shuffleOn: false
    property bool dragging: false          // une ligne est tenue : la liste ne doit pas être remplacée
    signal play(int index)
    signal seekTo(real sec)
    signal moveItem(int from, int to)
    signal removeItem(int index)
    signal action(string id)               // reverse, repeat, shuffle, remove, add
    readonly property real step: 44 * Theme.s
    // la liste est refaite après un déplacement, un retrait ou quand les durées arrivent : le cadre du clavier revient sur la bonne ligne
    function aim(i) { aimed = i; aimTimer.restart() }
    property int aimed: -1
    property int visited: -1               // ligne visée au clavier
    onItemsChanged: if (Focus.on && visited >= 0 && !aimTimer.running) aim(visited)
    Timer { id: aimTimer; interval: 30; onTriggered: { var r = rows.itemAt(Math.min(root.aimed, rows.count - 1)); if (r && Focus.on) Focus.go(r.zone) } }
    readonly property real first: kind === "queue" ? 64 : kind === "bookmarks" ? 60 : 15        // haut de la première ligne
    function two(n) { return (n < 10 ? "0" : "") + n }
    function long(t) { t = Math.floor(t); return two(Math.floor(t / 3600)) + ":" + two(Math.floor(t % 3600 / 60)) + ":" + two(t % 60) }
    function brief(t) { t = Math.round(t); return t >= 3600 ? Math.floor(t / 3600) + ":" + two(Math.floor(t % 3600 / 60)) + ":" + two(t % 60) : Math.floor(t / 60) + ":" + two(t % 60) }
    readonly property string total: {
        var s = 0; for (var i = 0; i < items.length; i++) s += items[i][3] || 0
        var m = Math.floor(s / 60)
        return s <= 0 ? "" : " - " + (m >= 60 ? Math.floor(m / 60) + "h " + m % 60 + "m" : m > 0 ? m + "m" : Math.round(s) + "s")
    }

    component Act: BarButton { id: act; property bool on: false; property string act: ""; cy: root.kind === "queue" ? 35 : 33; tint: Theme.textDim; onClicked: root.action(act.act)
        Rectangle { visible: act.on; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; width: 4 * Theme.s; height: width; radius: width / 2; color: Theme.accent } }
    PText {
        visible: root.kind !== "chapters"
        x: 28 * Theme.s; y: Math.round((root.kind === "queue" ? 35 : 33) * Theme.s - height / 2); color: Theme.textDim
        text: root.kind === "queue" ? (root.items.length === 1 ? qsTr("1 item") : qsTr("%1 items").arg(root.items.length)) + root.total
                                    : (root.items.length === 1 ? qsTr("1 Bookmark") : qsTr("%1 Bookmarks").arg(root.items.length))
    }
    Act { visible: root.kind === "queue"; cx: 212; name: "sort"; act: "reverse"; label: qsTr("Reverse the order") }
    Act { visible: root.kind === "queue"; cx: 251; name: "repeat_right"; act: "repeat"; on: root.repeatOn; label: root.repeatOn ? qsTr("Repeat off") : qsTr("Repeat on") }
    Act { visible: root.kind === "queue"; cx: 292; name: "shuffle_right"; act: "shuffle"; on: root.shuffleOn; label: root.shuffleOn ? qsTr("Shuffle off") : qsTr("Shuffle on") }
    Act { visible: root.kind !== "chapters"; cx: 332; name: "remove"; act: "remove"; label: root.kind === "queue" ? qsTr("Remove the last item") : qsTr("Remove the last bookmark") }
    Act { visible: root.kind !== "chapters"; cx: 368; name: "add"; act: "add"; label: root.kind === "queue" ? qsTr("Add files") : qsTr("Add a bookmark here") }

    PText { visible: root.items.length === 0 && root.kind !== "queue"; x: 28 * Theme.s; y: (root.first + 8) * Theme.s; color: Theme.textFaint
            text: root.kind === "chapters" ? qsTr("This video has no chapters") : qsTr("Press Ctrl+B to add one") }
    Flickable {
        id: flick
        y: root.first * Theme.s; width: parent.width; height: parent.height - y
        contentHeight: list.height + 12 * Theme.s; clip: true; boundsBehavior: Flickable.StopAtBounds
        Item {
            id: list
            readonly property bool roams: true
            width: parent.width; height: root.items.length * root.step
            Repeater {
                id: rows
                model: root.items
                Item {
                    id: row
                    readonly property Item zone: area
                    required property var modelData
                    required property int index
                    readonly property bool queue: root.kind === "queue"
                    property bool dragging: false
                    property real dragY: 0
                    readonly property real sec: Number(queue ? modelData[3] : modelData[1]) || 0
                    width: list.width; height: root.step
                    y: dragging ? dragY : index * root.step
                    z: dragging ? 5 : 1
                    Rectangle { x: 12 * Theme.s; y: 2 * Theme.s; width: 376 * Theme.s; height: 40 * Theme.s; radius: Theme.radiusInner; color: Theme.menuHover; visible: area.containsMouse || grip.containsMouse || row.dragging }
                    SvgIcon { visible: row.queue; x: 24 * Theme.s; y: 10 * Theme.s; name: "move"; color: Theme.ico }
                    PText { visible: root.kind === "chapters"; x: 24 * Theme.s; y: Math.round(22 * Theme.s - height / 2); text: row.index + 1; color: Theme.accent }
                    PText {
                        x: (row.queue ? 62 : root.kind === "chapters" ? 68 : 20) * Theme.s
                        width: time.x - x - 12 * Theme.s; elide: Text.ElideRight
                        y: Math.round(22 * Theme.s - height / 2)
                        text: String((row.queue ? row.modelData[1] : root.kind === "chapters" ? row.modelData[0] : row.modelData[2]) || "")      // vide le temps de changer d'onglet
                        color: row.queue && row.modelData[2] ? Theme.accent : Theme.heading
                    }
                    PText { id: time; x: 376 * Theme.s - width; y: Math.round(22 * Theme.s - height / 2); color: Theme.textDim
                            text: row.queue ? (row.sec > 0 ? root.brief(row.sec) : "") : root.long(row.sec) + (root.kind === "bookmarks" ? ":" + ("00" + Math.floor(row.sec * 1000 % 1000)).slice(-3) : "") }
                    Tap {
                        id: area
                        anchors.fill: parent
                        label: String((row.queue ? row.modelData[1] : root.kind === "chapters" ? row.modelData[0] : row.modelData[2]) || root.long(row.sec))
                        on: row.queue && !!row.modelData[2]
                        onActiveFocusChanged: if (activeFocus) root.visited = row.index; else if (Focus.item !== area && Focus.item !== null) root.visited = -1
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onContext: (x, y) => { if (root.kind === "chapters") return
                                               rowMenu.row = row.index; var p = row.mapToItem(root, x, y); rowMenu.x = Math.min(p.x, root.width - rowMenu.width); rowMenu.y = p.y; rowMenu.open() }
                        onTapped: { if (row.queue) root.play(row.index); else root.seekTo(row.sec) }
                        // Suppr retire la ligne ; Alt+haut et Alt+bas la déplacent dans la file
                        Keys.onDeletePressed: if (root.kind !== "chapters" && !(row.queue && row.modelData[2])) { root.aim(row.index); root.removeItem(row.index) }
                        Keys.onUpPressed: (e) => { if (row.queue && e.modifiers & Qt.AltModifier && row.index > 0) { root.aim(row.index - 1); root.moveItem(row.index, row.index - 1) } else e.accepted = false }
                        Keys.onDownPressed: (e) => { if (row.queue && e.modifiers & Qt.AltModifier && row.index < root.items.length - 1) { root.aim(row.index + 1); root.moveItem(row.index, row.index + 1) } else e.accepted = false }
                    }
                    MouseArea {
                        id: grip
                        visible: row.queue
                        width: 56 * Theme.s; height: parent.height; hoverEnabled: true; preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real from: 0
                        onPressed: (m) => { from = mapToItem(list, m.x, m.y).y; row.dragY = row.index * root.step; row.dragging = true; root.dragging = true }
                        onPositionChanged: (m) => { if (row.dragging) row.dragY = Math.max(0, Math.min(list.height - root.step, row.index * root.step + mapToItem(list, m.x, m.y).y - from)) }
                        onReleased: { var to = Math.round(row.dragY / root.step); var i = row.index; row.dragging = false; if (to !== i) root.moveItem(i, to); root.dragging = false }
                        onCanceled: { row.dragging = false; root.dragging = false }
                    }
                }
            }
        }
    }
    PMenu {
        id: rowMenu
        property int row: -1
        menuWidth: 220
        items: [{ id: "play", text: root.kind === "queue" ? qsTr("Play") : qsTr("Go to"), icon: "playback_duo" }, { id: "remove", text: qsTr("Remove"), icon: "remove", enabled: root.kind !== "queue" || !(root.items[rowMenu.row] || [])[2] }]
        onPicked: (id) => { if (id === "remove") root.removeItem(row); else if (root.kind === "queue") root.play(row); else root.seekTo(root.items[row][1]) }
    }
}
