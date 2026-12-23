import QtQuick

// Icône cliquable des barres du lecteur. `cx`, `cy` : centre, en unités du design depuis le coin du parent.
SvgIcon {
    id: root
    property real cx: 0
    property real cy: 0
    property bool active: false
    property string label: ""
    property color tint: Theme.ico
    signal clicked

    x: cx * Theme.s - width / 2
    y: cy * Theme.s - height / 2
    color: active ? Theme.accent : (area.containsMouse ? Theme.icoHover : tint)
    opacity: area.pressed ? 0.7 : 1

    Tap {
        id: area
        anchors.fill: parent
        anchors.margins: -6 * Theme.s
        label: root.label
        onTapped: root.clicked()
    }
}
