pragma Singleton
import QtQuick

// Navigation au clavier : Tab va d'un élément à l'autre, les flèches se déplacent dans une liste, une grille ou un menu de côté
// (tout objet qui a `roams: true`), et l'élément visé est encadré. Bouger la souris efface le cadre.
QtObject {
    id: root
    property bool on: false                // la dernière navigation s'est faite au clavier
    property Item item: null               // élément visé
    property Item fence: null              // quand un écran en couvre un autre, Tab reste dedans
    readonly property bool shown: on && item !== null && item.activeFocus
    signal moved

    function within(i, box) { for (var p = i; p; p = p.parent) if (p === box) return true; return false }
    function listOf(i) { for (var p = i ? i.parent : null; p; p = p.parent) if (p.roams === true) return p; return null }
    function members(box, out) {
        for (var i = 0; i < box.children.length; i++) {
            var c = box.children[i]
            if (!c.visible || !c.enabled) continue
            if (c.activeFocusOnTab) out.push(c); else members(c, out)
        }
        return out
    }
    function go(i, forward) {
        item = i; on = true
        i.forceActiveFocus(forward === false ? Qt.BacktabFocusReason : Qt.TabFocusReason)
        reveal(i); moved()
    }
    // Tab : une liste compte pour un seul arrêt, on y entre par le choix en cours ou par le premier élément visible
    function next(start, forward) {
        var box = listOf(start), i = start
        for (var n = 0; n < 3000; n++) {
            i = i.nextItemInFocusChain(forward)
            if (!i || i === start) return
            if ((fence && !within(i, fence)) || (box && within(i, box))) continue
            if (!i.activeFocusOnTab || !i.enabled || i.width <= 0 || i.height <= 0) continue
            var into = listOf(i)
            go(into ? entry(into) || i : i, forward)
            return
        }
    }
    function entry(box) {
        var best = null, score = 1e9
        for (var m of members(box, [])) {
            var p = m.mapToItem(box, 0, 0), s = p.y * 4 + p.x
            if (m.on === true) return m
            if (p.y > -4 && s < score) { best = m; score = s }
        }
        return best
    }
    // plus proche voisin dans la direction de la flèche
    function neighbour(i, key) {
        var box = listOf(i)
        if (!box) return null
        var dx = key === Qt.Key_Left ? -1 : key === Qt.Key_Right ? 1 : 0, dy = key === Qt.Key_Up ? -1 : key === Qt.Key_Down ? 1 : 0
        var a = i.mapToItem(box, i.width / 2, i.height / 2), best = null, score = 1e9
        for (var m of members(box, [])) {
            if (m === i) continue
            var b = m.mapToItem(box, m.width / 2, m.height / 2)
            var ahead = dx ? (b.x - a.x) * dx : (b.y - a.y) * dy, aside = dx ? Math.abs(b.y - a.y) : Math.abs(b.x - a.x)
            if (ahead < 4 || (dx && aside > Math.max(i.height, m.height) / 2)) continue
            var s = ahead + aside * (dx ? 2 : 0.5)
            if (s < score) { best = m; score = s }
        }
        return best
    }
    // fait défiler ce qui contient l'élément pour qu'il soit entier à l'écran
    function reveal(i) {
        for (var f = i.parent; f; f = f.parent) {
            if (f.contentY === undefined || f.contentHeight === undefined) continue
            var y = i.mapToItem(f, 0, 0).y, pad = Math.min(24 * Theme.s, Math.max(0, (f.height - i.height) / 2)), top = f.originY || 0
            var to = y < pad ? f.contentY + y - pad : y + i.height > f.height - pad ? f.contentY + y + i.height - f.height + pad : f.contentY
            f.contentY = Math.max(top - (f.topMargin || 0), Math.min(Math.max(top, top + f.contentHeight + (f.bottomMargin || 0) - f.height), to))
        }
    }
    function isPress(key) { return key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter }
    function isArrow(key) { return key === Qt.Key_Left || key === Qt.Key_Right || key === Qt.Key_Up || key === Qt.Key_Down }
}
