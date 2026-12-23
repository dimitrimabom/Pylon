import QtQuick
import QtQuick.Controls.Basic

// Menu flottant. items : [{ id, text, icon, key, items, checked, on, enabled }] ou { sep: true }.
// `iconItems` : l'icône de gauche est un bouton qui ouvre son propre petit menu.
// `second` : ce que demande un clic droit sur la ligne.
// `items` ouvre un sous-menu à droite (survol, clic ou flèche droite). `on` = choix actif d'un sous-menu : coche à gauche.
// Les lignes font 48 ; celles d'une liste déroulante 46 (rowHeight).
Popup {
    id: root
    property var items: []
    property real rowHeight: 48 * Theme.s
    property real maxHeight: parent ? parent.height : 10000
    property real corner: 8 * Theme.s
    property color fill: Theme.menuBg
    property real edge: 4 * Theme.s        // marge au-dessus de la première ligne et autour de la ligne active
    readonly property bool tight: edge < 3 * Theme.s       // liste déroulante : le texte d'une ligne sans icône commence à gauche
    readonly property bool hasIcons: items.some(i => i.icon !== undefined)
    property int current: -1
    signal picked(var id)
    property real menuWidth: hasIcons ? 375 : 265
    property PMenu owner: null             // menu qui a ouvert celui-ci
    property var child: null
    property int childRow: -1
    readonly property bool inside: hover.hovered || (child !== null && child.visible && child.inside)


    popupType: Popup.Item
    width: menuWidth * Theme.s
    height: Math.min(list.contentHeight + 2 * edge, maxHeight)
    padding: 0
    margins: 0
    focus: true
    closePolicy: child !== null && child.visible ? Popup.NoAutoClose : (owner ? Popup.CloseOnPressOutside : Popup.CloseOnPressOutside | Popup.CloseOnEscape)
    onAboutToShow: current = -1
    onAboutToHide: { openTimer.stop(); closeChild() }

    function usable(i) { return i >= 0 && i < items.length && !items[i].sep && items[i].enabled !== false }
    function move(d) {
        var i = current < 0 && d < 0 ? items.length : current
        do i += d; while (i >= 0 && i < items.length && !usable(i))
        if (usable(i)) { current = i; list.positionViewAtIndex(i, ListView.Contain) }
    }
    function pick(i) {
        if (!usable(i)) return
        if (items[i].items) { openChild(i, true); return }
        var id = items[i].id
        root.close(); root.picked(id)
    }
    function closeChild() { childRow = -1; if (child !== null && child.visible) { child.quiet = true; child.close() } }
    property bool quiet: false             // fermé par son menu parent ou au clavier : le parent reste comme il est
    function openChild(i, focusFirst, byIcon) {
        openTimer.stop()
        var sub = usable(i) ? (byIcon ? items[i].iconItems : items[i].items) : undefined
        if (!sub) return
        if (child === null) {
            var c = Qt.createComponent("PMenu.qml")
            child = c.createObject(root.parent, { owner: root })
            child.picked.connect(function (id) { child.quiet = true; root.close(); root.picked(id) })
            // clic en dehors des deux menus : tout se ferme
            child.closed.connect(function () { var q = child.quiet; child.quiet = false; root.childRow = -1
                                               if (!q && !hover.hovered) root.close(); else if (root.visible) list.forceActiveFocus() })
        }
        childRow = i
        child.items = sub
        if (byIcon) child.menuWidth = 280
        var gap = 12 * Theme.s, row = list.itemAtIndex(i)
        var rx = root.x + root.width + gap, ry = root.y + (row ? row.y - list.contentY : 0) - root.edge
        if (rx + child.width > root.parent.width) rx = Math.max(0, root.x - child.width - gap)
        child.x = byIcon ? root.x + 52 * Theme.s : rx
        child.y = Math.max(0, Math.min(ry, root.parent.height - child.height))
        child.quiet = false
        child.open()
        if (focusFirst) child.move(1)
    }
    Timer { id: openTimer; interval: 160; onTriggered: if (root.visible && root.current !== root.childRow && !root.items.some(i => i.iconItems)) { root.closeChild(); root.openChild(root.current, false) } }

    background: Rectangle {
        color: root.fill
        radius: root.corner
        Shadow { radius: root.corner }
    }
    contentItem: ListView {
        id: list
        focus: true
        Keys.onShortcutOverride: (e) => e.accepted = [Qt.Key_Up, Qt.Key_Down, Qt.Key_Left, Qt.Key_Right, Qt.Key_Escape, Qt.Key_Space, Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Home, Qt.Key_End].indexOf(e.key) >= 0
        HoverHandler { id: hover }
        clip: contentHeight > height
        topMargin: root.edge; bottomMargin: root.edge
        boundsBehavior: Flickable.StopAtBounds
        model: root.items
        Keys.onDownPressed: root.move(1)
        Keys.onUpPressed: root.move(-1)
        Keys.onReturnPressed: root.pick(root.current)
        Keys.onEnterPressed: root.pick(root.current)
        Keys.onSpacePressed: root.pick(root.current)
        Keys.onTabPressed: root.move(1)
        Keys.onBacktabPressed: root.move(-1)
        Keys.onPressed: (e) => {
            var it = root.items[root.current] || {}
            if (e.key === Qt.Key_Home) { root.current = -1; root.move(1) } else if (e.key === Qt.Key_End) { root.current = -1; root.move(-1) }
            else if (e.key === Qt.Key_Delete && it.second) { root.close(); root.picked(it.second) }                 // ce que fait un clic droit
            else if (e.key === Qt.Key_Menu && it.iconItems) root.openChild(root.current, true, true)
            else return
            e.accepted = true
        }
        Keys.onRightPressed: root.openChild(root.current, true)
        Keys.onLeftPressed: if (root.owner) { root.quiet = true; root.close() }
        Keys.onEscapePressed: { root.quiet = true; root.close() }
        delegate: Item {
            id: line
            required property var modelData
            required property int index
            readonly property bool sep: modelData.sep === true
            readonly property bool sub: modelData.sub === true || modelData.items !== undefined
            width: ListView.view.width
            height: sep ? Math.max(1, Theme.s) : root.rowHeight
            Rectangle { visible: line.sep; x: root.edge; width: parent.width - 2 * root.edge; height: parent.height; color: Theme.separator }
            Rectangle {
                visible: !line.sep && (line.modelData.checked === true || line.modelData.on === true || root.current === line.index || root.childRow === line.index)
                x: root.edge; width: parent.width - 2 * root.edge; height: parent.height
                radius: Theme.radiusInner
                color: Theme.menuHover
            }
            SvgIcon {
                visible: line.modelData.icon !== undefined
                name: line.modelData.on === true ? "check_active" : line.modelData.icon || ""
                x: (root.tight ? 16 : 18) * Theme.s; anchors.verticalCenter: parent.verticalCenter
                opacity: line.modelData.enabled === false ? 0.4 : 1
            }
            PText {
                visible: !line.sep
                x: root.tight ? (line.modelData.icon ? 50 : 16) * Theme.s : (root.hasIcons ? 52 : 18) * Theme.s
                width: parent.width - x - 40 * Theme.s
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
                text: line.modelData.text || ""
                color: line.modelData.enabled === false ? Theme.textOff : line.modelData.dim ? Theme.textDim : Theme.text
            }
            PText {
                visible: !line.sep && line.modelData.key !== undefined
                anchors.right: parent.right; anchors.rightMargin: 18 * Theme.s
                anchors.verticalCenter: parent.verticalCenter
                text: line.modelData.key || ""
                color: Theme.textDim
            }
            SvgIcon {
                visible: line.sub || line.modelData.checked === true
                name: line.sub ? "chevron_right" : "check_active"
                anchors.right: parent.right; anchors.rightMargin: (root.tight ? 16 : 18) * Theme.s
                anchors.verticalCenter: parent.verticalCenter
            }
            Accessible.role: Accessible.MenuItem
            Accessible.name: line.modelData.text || ""
            Accessible.focusable: true
            Accessible.focused: root.current === line.index && list.activeFocus
            Accessible.checked: line.modelData.checked === true || line.modelData.on === true
            Accessible.onPressAction: root.pick(line.index)
            MouseArea {
                anchors.fill: parent
                enabled: root.usable(line.index)
                acceptedButtons: line.modelData.second ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: { root.current = line.index; openTimer.restart() }
                onClicked: (m) => { if (m.button === Qt.RightButton) { var what = line.modelData.second; root.close(); root.picked(what) } else if (line.modelData.iconItems && m.x < 48 * Theme.s) root.openChild(line.index, false, true); else root.pick(line.index) }
            }
        }
    }
}
