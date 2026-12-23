import QtQuick

// Ligne d'un panneau : libellé à gauche, réglage à droite, tous deux centrés sur `cy` (compté depuis le haut de la ligne).
Item {
    id: root
    property real h: 53
    property real cy: h / 2
    property real cx: 24
    property real rightEdge: 380
    property string label: ""
    property string valueText: ""
    default property alias control: slot.data
    Component.onCompleted: { for (var i = 0; i < slot.children.length; i++) { var c = slot.children[i]; if (c.naming === "") c.naming = Qt.binding(() => root.label) } }      // nom lu par les lecteurs d'écran
    width: 400 * Theme.s
    height: h * Theme.s
    PText { x: root.cx * Theme.s; y: Math.round(root.cy * Theme.s - height / 2); text: root.label; color: Theme.textDim }
    PText { visible: text !== ""; x: root.rightEdge * Theme.s - width; y: Math.round(root.cy * Theme.s - height / 2); text: root.valueText; color: Theme.textDim }
    Item { id: slot; x: root.rightEdge * Theme.s - childrenRect.width; y: root.cy * Theme.s - childrenRect.height / 2; width: childrenRect.width; height: childrenRect.height }
}
