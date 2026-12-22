import QtQuick

// Barre de progression : piste presque noire, partie jouée en teinte sombre de l'accent,
// petite poignée de 5 unités à l'extrémité (mesuré sur le design).
Item {
    id: root
    property real value: 0          // 0 à 1
    signal moved(real v)
    property var marks: []          // secondes des signets
    property real duration: 0       // secondes, pour l'infobulle de survol
    property bool syncMode: false   // frise des sous-titres sur la barre + boutons ‹ − + ›
    property var cues: []           // [début s, fin s, texte]
    property real delaySec: 0
    signal delayStep(int ms)
    signal cueJump(int dir)
    readonly property real lx: syncMode ? 62 * Theme.s : 0
    function fmt(t) { t = Math.floor(t); var h = Math.floor(t / 3600), m = Math.floor(t % 3600 / 60), s = t % 60; return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (s < 10 ? "0" : "") + s }

    implicitHeight: 16 * Theme.s
    readonly property real usable: width - 2 * lx - 7 * Theme.s

    Rectangle {
        x: root.lx; width: parent.width - 2 * root.lx; height: parent.height
        radius: 3 * Theme.s
        color: Theme.track
        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        // frise des sous-titres : passés en teinte sombre de l'accent, à venir en gris
        Repeater {
            model: root.syncMode && root.duration > 0 ? root.cues : []
            Rectangle {
                readonly property real a: modelData[0] + root.delaySec
                readonly property real b: modelData[1] + root.delaySec
                x: 3.5 * Theme.s + a / root.duration * root.usable
                width: Math.max(1.5, (b - a) / root.duration * root.usable)
                y: 2 * Theme.s; height: parent.height - 4 * Theme.s
                z: 3
                color: a / root.duration < root.value ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.38) : Theme.popupHover
            }
        }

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

    component SyncBtn: Rectangle {
        property string label
        signal clicked
        width: 24 * Theme.s; height: parent.height; radius: 4 * Theme.s
        color: sb.pressed ? Qt.darker(Theme.accent, 1.3) : Theme.accent
        Text { anchors.centerIn: parent; text: parent.label; color: "#0B0B0B"; font.pixelSize: Theme.textPx(9); font.bold: true }
        MouseArea { id: sb; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }
    Row {
        visible: root.syncMode; x: 0; spacing: 3 * Theme.s; height: parent.height
        SyncBtn { label: "‹"; onClicked: root.cueJump(-1) }
        SyncBtn { label: "−"; onClicked: root.delayStep(-100) }
    }
    Row {
        visible: root.syncMode; x: parent.width - width; spacing: 3 * Theme.s; height: parent.height
        SyncBtn { label: "+"; onClicked: root.delayStep(100) }
        SyncBtn { label: "›"; onClicked: root.cueJump(1) }
    }
    MouseArea {
        id: ma2
        anchors.fill: parent
        anchors.leftMargin: root.lx; anchors.rightMargin: root.lx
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
        x: Math.max(0, Math.min(root.width - width, ma2.hx + root.lx - width / 2))
        y: -height - 6 * Theme.s
        width: tt.implicitWidth + 14 * Theme.s; height: 22 * Theme.s; radius: 4 * Theme.s
        color: Theme.popupBg; border.color: Theme.divider
        Text { id: tt; anchors.centerIn: parent; text: root.fmt(tip.frac * root.duration); color: Theme.libBright; font.pixelSize: Theme.textPx(7.8) }
    }
}
