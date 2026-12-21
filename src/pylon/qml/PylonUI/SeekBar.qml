import QtQuick

// Barre de progression : piste presque noire, partie jouée en teinte sombre de l'accent,
// petite poignée de 5 unités à l'extrémité (mesuré sur le design).
Item {
    id: root
    property real value: 0          // 0 à 1
    signal moved(real v)
    property var marks: []          // secondes des signets
    property real duration: 0       // secondes, pour l'infobulle de survol
    function fmt(t) { t = Math.floor(t); var h = Math.floor(t / 3600), m = Math.floor(t % 3600 / 60), s = t % 60; return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (s < 10 ? "0" : "") + s }

    implicitHeight: 16 * Theme.s
    readonly property real usable: width - 7 * Theme.s

    Rectangle {
        anchors.fill: parent
        radius: 3 * Theme.s
        color: Theme.track

        Repeater {
            model: root.duration > 0 ? root.marks : []
            Rectangle { x: 3.5 * Theme.s + modelData[1] / root.duration * root.usable; y: -3 * Theme.s; width: 2 * Theme.s; height: parent.height + 6 * Theme.s; color: Theme.libBright; z: 2 }
        }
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
        id: ma2
        anchors.fill: parent
        anchors.topMargin: -4 * Theme.s
        anchors.bottomMargin: -4 * Theme.s
        cursorShape: Qt.PointingHandCursor
        onPressed: (m) => root.seekTo(m.x)
        hoverEnabled: true
        onPositionChanged: (m) => { hx = m.x; if (pressed) root.seekTo(m.x) }
        property real hx: 0
    }
    Rectangle {
        id: tip
        readonly property real frac: Math.max(0, Math.min(1, (ma2.hx - 3.5 * Theme.s) / root.usable))
        visible: ma2.containsMouse && root.duration > 0
        x: Math.max(0, Math.min(root.width - width, ma2.hx - width / 2))
        y: -height - 6 * Theme.s
        width: tt.implicitWidth + 14 * Theme.s; height: 22 * Theme.s; radius: 4 * Theme.s
        color: Theme.popupBg; border.color: Theme.divider
        Text { id: tt; anchors.centerIn: parent; text: root.fmt(tip.frac * root.duration); color: Theme.libBright; font.pixelSize: Theme.textPx(7.8) }
    }
}
