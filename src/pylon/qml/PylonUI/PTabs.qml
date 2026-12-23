import QtQuick

// En-tête d'onglets d'un panneau (50 de haut) : icône + nom, trait accent sous l'onglet actif.
// tabs : [{ id, label, icon, active }] (active = icône affichée quand l'onglet est ouvert)
Item {
    id: root
    property var tabs: []
    property string current: ""
    signal picked(string id)
    Accessible.role: Accessible.PageTabList
    Accessible.name: (tabs.find(t => t.id === current) || {}).label || ""
    Accessible.focusable: true
    readonly property bool ringIn: true

    implicitWidth: 400 * Theme.s
    implicitHeight: 50 * Theme.s
    activeFocusOnTab: true
    function step(d) {
        var i = tabs.findIndex(t => t.id === current) + d
        if (i >= 0 && i < tabs.length) picked(tabs[i].id)
    }
    Keys.onShortcutOverride: (e) => e.accepted = e.key === Qt.Key_Left || e.key === Qt.Key_Right
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)

    Rectangle {
        anchors.fill: parent
        color: Theme.header
        topLeftRadius: Theme.radiusPanel; topRightRadius: Theme.radiusPanel
    }
    // trois onglets : largeurs égales ; quatre : chacun à la largeur de son contenu, espaces égaux
    readonly property bool even: tabs.length < 4
    readonly property real side: 14 * Theme.s
    readonly property real used: { var w = 0; for (var i = 0; i < cells.count; i++) w += cells.itemAt(i) ? cells.itemAt(i).hug : 0; return w }
    Row {
        x: root.side
        height: parent.height
        spacing: root.even ? 18 * Theme.s : Math.max(0, (root.width - 2 * root.side - root.used) / Math.max(1, root.tabs.length - 1))
        Repeater {
            id: cells
            model: root.tabs
            delegate: Item {
                id: cell
                required property var modelData
                readonly property bool on: modelData.id === root.current
                readonly property real hug: inside.implicitWidth + 12 * Theme.s
                width: root.even ? (root.width - 2 * root.side - 18 * Theme.s * (root.tabs.length - 1)) / root.tabs.length : hug
                height: root.height
                Row {
                    id: inside
                    anchors.centerIn: parent; anchors.verticalCenterOffset: -Theme.s
                    spacing: 8 * Theme.s
                    SvgIcon {
                        size: 20 * Theme.s
                        anchors.verticalCenter: parent.verticalCenter
                        name: cell.on && cell.modelData.active ? cell.modelData.active : cell.modelData.icon
                        color: cell.on ? Theme.ico : (area.containsMouse ? Theme.textDim : Theme.textFaint)
                        accentColor: cell.on ? Theme.accent : color      // les icônes bicolores deviennent grises quand l'onglet est fermé
                        accentMidColor: accentColor
                    }
                    PText { anchors.verticalCenter: parent.verticalCenter; text: cell.modelData.label; font.pixelSize: Theme.fontSmall; color: cell.on ? Theme.text : Theme.textDim }
                }
                Rectangle { visible: cell.on; width: parent.width; height: 2 * Theme.s; anchors.bottom: parent.bottom; color: Theme.accent }
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.label
                Accessible.selected: on
                Accessible.onPressAction: root.picked(modelData.id)
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(cell.modelData.id) }
            }
        }
    }
}
