import QtQuick
import QtQuick.Shapes

// Volume en coin (89 x 28), formes de icons/volume_steps.svg : piste, puis dégradé coupé à la valeur.
Item {
    id: root
    property real value: 0.35       // 0 à 1
    signal moved(real v)

    width: 89 * Theme.s; height: 28 * Theme.s
    readonly property real minimumValue: 0
    readonly property real maximumValue: 1
    readonly property real stepSize: 0.025
    function nudge(d) { moved(Math.max(0, Math.min(1, value + d * stepSize))) }
    activeFocusOnTab: true
    Keys.onShortcutOverride: (e) => e.accepted = Focus.on && Focus.isArrow(e.key)
    Keys.onPressed: (e) => { if (!Focus.isArrow(e.key)) return; nudge(e.key === Qt.Key_Right || e.key === Qt.Key_Up ? 1 : -1); e.accepted = true }
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Volume")
    Accessible.focusable: true
    Accessible.onIncreaseAction: nudge(1)
    Accessible.onDecreaseAction: nudge(-1)

    function tone(c) { return Theme.light ? Theme.mix(Theme.swatchEdge, Qt.color(c), 0.2) : Theme.shade(Qt.color(c), 0.8) }
    component Wedge: Shape {
        property alias path: svg.path
        property alias fill: sp.fillColor
        property alias gradient: sp.fillGradient
        width: 89; height: 28
        scale: Theme.s; transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath { id: sp; strokeColor: "transparent"; PathSvg { id: svg } }
    }

    Wedge { fill: Theme.volumeTrack; path: "M3.5976 19.3638C1.5547 19.1572 0 17.4374 0 15.3841V12.6159C0 10.5626 1.5547 8.8428 3.5976 8.6362L85.698 .3339C87.465 .1552 89 1.5425 89 3.3187V24.6813C89 26.4575 87.465 27.8448 85.698 27.6661Z" }
    Item {
        width: Math.max(0, Math.min(1, root.value)) * root.width; height: root.height
        clip: true
        Wedge {
            path: "M3.2918 18.187C2.2734 18.081 1.5 17.222 1.5 16.198V12.802C1.5 11.778 2.2734 10.919 3.2918 10.812L85.292 2.231C86.472 2.108 87.5 3.033 87.5 4.22V24.78C87.5 25.967 86.472 26.892 85.292 26.769Z"
            gradient: LinearGradient {
                x1: 0; y1: 0; x2: 89; y2: 0
                GradientStop { position: Theme.volumeStops[0][0]; color: root.tone(Theme.volumeStops[0][1]) }
                GradientStop { position: Theme.volumeStops[1][0]; color: root.tone(Theme.volumeStops[1][1]) }
                GradientStop { position: Theme.volumeStops[2][0]; color: root.tone(Theme.volumeStops[2][1]) }
                GradientStop { position: Theme.volumeStops[3][0]; color: root.tone(Theme.volumeStops[3][1]) }
            }
        }
    }

    MouseArea {
        id: area
        readonly property real over: 5 * Theme.s
        anchors.fill: parent
        anchors.margins: -over
        cursorShape: Qt.PointingHandCursor
        function set(px) { root.moved(Math.max(0, Math.min(1, (px - over) / root.width))) }
        onPressed: (m) => set(m.x)
        onPositionChanged: (m) => { if (pressed) set(m.x) }
        onWheel: (w) => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.025 : -0.025))))
    }
}
