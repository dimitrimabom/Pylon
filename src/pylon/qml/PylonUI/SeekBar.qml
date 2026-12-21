import QtQuick

// Barre de progression : piste presque noire, partie jouée en teinte sombre de l'accent,
// petite poignée de 5 unités à l'extrémité (mesuré sur le design).
Item {
    id: root
    property real value: 0          // 0 à 1
    signal moved(real v)

    implicitHeight: 16 * Theme.s
    readonly property real usable: width - 7 * Theme.s

    Rectangle {
        anchors.fill: parent
        radius: 3 * Theme.s
        color: Theme.track

        Rectangle {
            id: fill
            x: Theme.s
            y: Theme.s
            height: parent.height - 2 * Theme.s
            width: Math.max(0, root.value * root.usable)
            radius: 2 * Theme.s
            color: Theme.trackFill
        }
        Rectangle {
            x: fill.x + fill.width
            y: Theme.s
            width: 5 * Theme.s
            height: parent.height - 2 * Theme.s
            radius: 1.5 * Theme.s
            color: Theme.accent
        }
    }

    function seekTo(px) {
        root.moved(Math.max(0, Math.min(1, (px - 3.5 * Theme.s) / root.usable)))
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: -4 * Theme.s
        anchors.bottomMargin: -4 * Theme.s
        cursorShape: Qt.PointingHandCursor
        onPressed: (m) => root.seekTo(m.x)
        onPositionChanged: (m) => { if (pressed) root.seekTo(m.x) }
    }
}
