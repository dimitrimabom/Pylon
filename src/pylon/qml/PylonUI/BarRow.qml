import QtQuick

// Une rangée d'éléments, placés de gauche à droite. Tout est en unités du design.
// La barre de lecture prend la place libre ; sans elle, ce sont les espaces. Entre deux espaces, le groupe est centré sur la barre.
Item {
    id: root
    property BarInfo info
    property string name: "lower"             // top, upper ou lower
    property var items: []
    property real cy: 27                      // milieu de la rangée
    property real lead: 20                    // marges
    property real tail: 20
    property bool editing: false
    property bool brief: false                // petite fenêtre : pas de durée totale
    property var editor: null
    readonly property bool isTop: name === "top"
    readonly property real unit: width / Theme.s

    FontMetrics { id: fm; font.family: "Inter"; font.pixelSize: Theme.fontBase; font.hintingPreference: Font.PreferNoHinting }

    readonly property var windowKeys: ["minimize", "maximize", "fullscreen", "close"]
    readonly property var transport: ["prev", "play", "next", "backward10", "backward15", "forward10", "forward15", "replay", "stop"]
    readonly property var texts: ["title", "fileName", "artist", "folderText", "playlistText"]
    readonly property var firm: ["spacer", "menu", "close", "minimize", "maximize", "prev", "play", "next", "seek", "volume"]      // gardés quand la place manque
    function isText(id) { return texts.indexOf(id) >= 0 }
    function textFor(id) { return info.textOf(id) || (editing ? info.defs[id][1] : "") }
    function room(text) { return text === "" ? 0 : Math.ceil(fm.advanceWidth(text) / Theme.s) }

    // écart entre deux voisins
    function gap(a, b) {
        if (a === "divider" || b === "divider" || (a === "spacer" && b === "spacer")) return 0
        if (windowKeys.indexOf(a) >= 0 && windowKeys.indexOf(b) >= 0) return 0
        if (a === "spacer" || b === "spacer") return 8
        if ((transport.indexOf(a) >= 0 && transport.indexOf(b) >= 0) || (a === "menu" && b === "sidebar")) return 8
        if (b === "seek" || b === "queue") return 20
        if (a === "seek" || a === "volume" || b === "volume" || b === "fullscreen") return 15
        return isText(a) && !isText(b) ? 5 : 12
    }
    function natural(id) {
        if (id === "spacer") return 0
        if (id === "divider") return 22
        if (id === "play") return 54
        if (id === "volume") return 130
        if (id === "seek") return 230
        if (windowKeys.indexOf(id) >= 0) return 36
        if (id === "folder") return 38 + room(info.folderName)
        if (isText(id)) { var t = room(textFor(id)); return t === 0 ? 0 : 14 + Math.min(t, isTop ? Math.max(0, unit - 520) : 420) }
        return 30
    }

    // [{ x, w }] pour chaque élément ; w = 0 : pas montré
    readonly property var slots: {
        var n = items.length, w = [], x = [], i, avail = unit - lead - tail
        for (i = 0; i < n; i++) w[i] = natural(items[i])
        var gone = (i) => w[i] <= 0 && items[i] !== "spacer"
        function span(a, b) {                 // largeur occupée de a (compris) à b (exclu), écarts compris
            var t = 0, last = -1
            for (var j = a; j < b; j++) { if (gone(j)) continue; if (last >= 0) t += gap(items[last], items[j]); t += w[j]; last = j }
            return t
        }
        // place manquante : les textes se resserrent, puis les éléments secondaires disparaissent, du dernier au premier
        var over = span(0, n) - avail
        for (i = 0; i < n && over > 0; i++)
            if (isText(items[i]) || items[i] === "folder") { var cut = Math.min(over, w[i] - (items[i] === "folder" ? 38 : 40)); if (cut > 0) { w[i] -= cut; over -= cut } }
        for (i = n - 1; i >= 0 && span(0, n) > avail; i--) if (firm.indexOf(items[i]) < 0) w[i] = 0

        var flex = []
        for (i = 0; i < n; i++) if (items[i] === "spacer") flex.push(i)
        var free = Math.max(0, avail - span(0, n)), seek = items.indexOf("seek")
        if (seek >= 0) w[seek] += free
        else if (flex.length === 2) {
            var a = flex[0], b = flex[1], mid = span(a + 1, b)
            var left = lead + span(0, a + 1), right = unit - tail - span(b, n)            // bords du terrain du milieu
            if (a + 1 < b) { left += gap("spacer", items[a + 1]); right -= gap(items[b - 1], "spacer") }
            var want = (unit - mid) / 2
            var f = isTop ? items.slice(0, a).indexOf("folder") : -1
            if (f >= 0 && left + 4 > want) { var less = Math.min(w[f] - 38, left + 4 - want); w[f] -= less; left -= less }      // un long nom de dossier s'arrête avant le titre
            want = Math.max(left, Math.min(want, right - mid))
            w[a] = Math.max(0, want - left); w[b] = Math.max(0, right - mid - want)
        } else for (i = 0; i < flex.length; i++) w[flex[i]] = free / flex.length

        var at = lead, prev = -1, out = []
        for (i = 0; i < n; i++) {
            if (gone(i)) { out[i] = { x: at, w: 0 }; continue }
            if (prev >= 0) at += gap(items[prev], items[i])
            out[i] = { x: at, w: w[i] }; at += w[i]; prev = i
        }
        return out
    }
    function slotOf(id) { var i = items.indexOf(id); return i >= 0 && slots[i] ? slots[i] : null }
    // rang où un élément lâché en `x` viendrait se placer, et endroit où le montrer
    function rankAt(x) { var k = 0; while (k < slots.length && slots[k].x + slots[k].w / 2 < x) k++; return k }
    function edgeAt(k) {
        if (slots.length === 0) return lead
        if (k >= slots.length) { var z = slots[slots.length - 1]; return z.x + z.w + 4 }
        return k === 0 ? slots[0].x - 4 : (slots[k - 1].x + slots[k - 1].w + slots[k].x) / 2
    }

    function cellAt(i) { return cells.itemAt(i) }
    Repeater {
        id: cells
        model: root.items
        Item {
            id: cell
            required property string modelData
            required property int index
            readonly property var slot: root.slots[index] || { x: 0, w: 0 }
            readonly property string kind: modelData === "play" || modelData === "seek" || modelData === "volume" || modelData === "folder" || modelData === "divider" || modelData === "spacer" || modelData === "thumbnail" ? modelData
                                         : root.isText(modelData) ? "text" : "icon"
            x: slot.x * Theme.s; width: slot.w * Theme.s; height: root.height
            visible: slot.w > 0
            opacity: root.editor && root.editor.lifted(root.name, index) ? 0.35 : 1
            Loader {
                anchors.fill: parent
                enabled: !root.editing
                sourceComponent: ({ play: playPart, seek: seekPart, volume: volumePart, folder: folderPart, divider: dividerPart, thumbnail: thumbPart, text: textPart, icon: iconPart })[cell.kind] || null
                property string ident: cell.modelData
                property real cellW: cell.slot.w
            }
            // mode personnalisation : un cadre, et l'élément se prend au lieu de se cliquer
            Dashes {
                visible: root.editing && !(root.isTop && cell.modelData === "spacer")
                readonly property real h: cell.kind === "play" ? 34 : cell.kind === "seek" || cell.kind === "volume" || cell.kind === "spacer" ? 36
                                        : root.windowKeys.indexOf(cell.modelData) >= 0 ? 24 : root.isTop || ["prev", "next", "menu", "sidebar"].indexOf(cell.modelData) >= 0 || cell.kind === "text" || cell.kind === "folder" || cell.kind === "divider" ? 28 : 32
                y: (root.cy - h / 2) * Theme.s; width: cell.width; height: h * Theme.s
            }
            readonly property Item zone: grab
            MouseArea {
                id: grab
                readonly property bool fixed: root.isTop && cell.modelData === "spacer"
                // au clavier : gauche et droite déplacent, haut et bas changent de rangée, Suppr range dans la boîte
                activeFocusOnTab: root.editing && !fixed
                Keys.onPressed: (e) => {
                    if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) root.editor.shift(root.name, cell.index, e.key === Qt.Key_Right ? 1 : -1)
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_Down) root.editor.hop(root.name, cell.index, e.key === Qt.Key_Down ? 1 : -1)
                    else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) root.editor.putAway(root.name, cell.index)
                    else return
                    e.accepted = true
                }
                Accessible.role: Accessible.Button
                Accessible.name: root.info.defs[cell.modelData][1]
                Accessible.focusable: true
                enabled: root.editing; visible: enabled
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: (m) => { if (!(root.isTop && cell.modelData === "spacer")) root.editor.grab(cell.modelData, { row: root.name, index: cell.index }, mapToItem(null, m.x, m.y)) }
                onPositionChanged: (m) => { if (pressed) root.editor.drag(mapToItem(null, m.x, m.y)) }
                onReleased: root.editor.drop()
                onCanceled: root.editor.cancel()
            }
        }
    }

    component Time: PText {
        property real startX: 0               // bord gauche fixe : l'heure ne tremble pas quand les chiffres changent de largeur
        x: Math.round((parent.parent.x / Theme.s + startX) * Theme.s) - parent.parent.x
        y: Math.round(root.cy * Theme.s - height / 2)
        font.features: { "calt": 0 }          // l'étoile reste en haut
        font.letterSpacing: 0.5 * Theme.s
    }

    Component {
        id: iconPart
        Item {
            readonly property bool on: root.info.activeItems.indexOf(ident) >= 0
            BarButton {
                cx: cellW / 2; cy: root.cy
                name: ident === "sidebar" && root.info.sidebarOpen ? "sidebar_active" : ident === "favorite" && parent.on ? "favorite_active" : root.info.defs[ident][0]
                label: root.info.defs[ident][1]
                active: parent.on && ident !== "favorite" && !(root.isTop && ident === "fullscreen")
                onClicked: root.info.acted(ident)
            }
        }
    }
    Component {
        id: playPart
        Item {
            readonly property real inset: root.editing ? 3 : 0
            PlayButton { x: parent.inset * Theme.s; y: (root.cy - 14) * Theme.s; width: (54 - 2 * parent.inset) * Theme.s; playing: root.info.playing; onClicked: root.info.acted("play") }
        }
    }
    Component {
        id: seekPart
        Item {
            // sur la frise, les deux heures sont celles des bords visibles, suivies d'une étoile
            Time { startX: root.info.syncOn ? 2 : root.info.music && root.items.indexOf("forward15") >= 0 ? 5.5 : 6.5
                   text: root.info.syncOn ? root.info.fmt(seek.at(0)) + "*" : root.info.timeText || root.info.fmt(root.info.position * root.info.durationSec) }
            SeekBar {
                id: seek
                x: 84 * Theme.s; y: (root.cy - 14) * Theme.s
                width: Math.max(60, cellW - (root.brief ? 80 : 168)) * Theme.s; height: 28 * Theme.s
                value: root.info.position
                duration: root.info.durationSec
                marks: root.info.marks
                wave: root.info.wave
                syncMode: root.info.syncOn; cues: root.info.syncCues; delaySec: root.info.syncDelay
                onDelayStep: (ms) => root.info.delayStep(ms)
                onCueJump: (d) => root.info.cueJump(d)
                onMoved: (v) => root.info.seekMoved(v)
                onHovered: (sec, px) => root.info.seekHovered(sec, seek.mapToItem(null, px, 0).x)
            }
            Time { visible: !root.brief; startX: cellW - (root.info.syncOn ? 74 : 70); text: root.info.syncOn ? root.info.fmt(seek.at(seek.unit)) + "*" : root.info.fmt(root.info.durationSec) }
        }
    }
    Component {
        id: volumePart
        Item {
            BarButton { cx: 17; cy: root.cy; name: root.info.volume <= 0 ? "volume_mute" : "volume_high"; label: qsTr("Mute"); onClicked: root.info.acted("mute") }
            VolumeWedge { x: 37 * Theme.s; y: (root.cy - 14) * Theme.s; value: root.info.volume; onMoved: (v) => root.info.volumeMoved(v) }
        }
    }
    Component {
        id: folderPart
        Item {
            SvgIcon { x: 3 * Theme.s; y: root.cy * Theme.s - height / 2; name: "folder"; color: fa.containsMouse ? Theme.icoHover : Theme.ico }
            PText {
                x: 33 * Theme.s; y: Math.round(root.cy * Theme.s - height / 2)
                width: Math.min(implicitWidth, Math.max(0, cellW - 37) * Theme.s)
                elide: Text.ElideRight
                text: root.info.folderName
                color: fa.containsMouse ? Theme.icoHover : Theme.text
            }
            Tap { id: fa; anchors.fill: parent; label: root.info.folderName; onTapped: root.info.acted("folder") }
        }
    }
    Component {
        id: textPart
        Item {
            PText {
                readonly property real from: parent.parent.parent ? parent.parent.parent.x : 0        // au pixel entier de la fenêtre, pas de la case
                width: Math.min(implicitWidth, Math.max(0, cellW - 12) * Theme.s)
                x: Math.round(from + (parent.width - width) / 2) - from; y: Math.round(root.cy * Theme.s - height / 2)
                elide: Text.ElideMiddle
                text: root.textFor(ident)
            }
        }
    }
    Component {
        id: dividerPart
        Item { Rectangle { x: 10 * Theme.s; y: (root.cy - 9) * Theme.s; width: 2 * Theme.s; height: 18 * Theme.s; color: Theme.barDivider } }
    }
    Component {
        id: thumbPart
        Item {
            Rectangle {
                x: 3 * Theme.s; y: (root.cy - 12) * Theme.s; width: 24 * Theme.s; height: width; color: Theme.barDivider
                Image { anchors.fill: parent; source: root.info.thumb; fillMode: Image.PreserveAspectCrop; sourceSize.height: 96; asynchronous: true }
            }
        }
    }
}
