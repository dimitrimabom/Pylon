import QtQuick

// « Expand Settings » : une barre fermée ; ouverte, une feuille plus claire avec ses curseurs (`rows`, voir Fx) ou un contenu libre.
Item {
    id: root
    property var rows: []
    property bool open: false
    property bool showcase: false          // planche de comparaison : valeurs du design
    property real bodyHeight: 58 + 76 * rows.length
    default property alias body: free.data
    width: 400 * Theme.s
    height: (open ? bodyHeight : 48) * Theme.s
    clip: true

    Rectangle {
        x: 20 * Theme.s
        width: 360 * Theme.s; height: parent.height
        radius: Theme.radiusInner
        color: root.open ? Theme.windowBg : Theme.track
        PText { x: 16 * Theme.s; y: Math.round(23.5 * Theme.s - height / 2); text: root.open ? qsTr("Collapse Settings") : qsTr("Expand Settings"); color: Theme.textDim }
        SvgIcon { x: 326 * Theme.s; y: 12 * Theme.s; name: root.open ? "chevron_down" : "chevron_right"; color: head.containsMouse ? Theme.icoHover : Theme.textDim }
        Tap { id: head; width: parent.width; height: (root.open ? 44 : 48) * Theme.s; label: root.open ? qsTr("Collapse Settings") : qsTr("Expand Settings"); onTapped: root.open = !root.open }
        Repeater {
            model: root.open ? root.rows : []
            FxSlider { required property var modelData; required property int index; def: modelData; showcase: root.showcase; y: (49 + 76 * index) * Theme.s }
        }
        Item { id: free; visible: root.open; anchors.fill: parent }
    }
}
