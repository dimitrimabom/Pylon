import QtQuick
import QtQuick.Shapes

// Cadre en pointillés (4 sur 8 environ), avec un angle plein à chaque coin.
Shape {
    id: root
    property color color: Theme.dash
    preferredRendererType: Shape.CurveRenderer
    component Side: ShapePath {
        id: side
        property real x1
        property real y1
        property real x2
        property real y2
        readonly property real len: Math.max(1, Math.abs(x2 - x1) + Math.abs(y2 - y1))
        readonly property real step: len / Math.max(1, Math.round(len / (7.6 * Theme.s))) / Math.max(1, strokeWidth)
        strokeColor: root.color; strokeWidth: Math.max(1, Theme.s); fillColor: "transparent"
        strokeStyle: ShapePath.DashLine; capStyle: ShapePath.FlatCap
        dashPattern: [step * 0.5, step * 0.5]; dashOffset: step * 0.25
        startX: x1; startY: y1
        PathLine { x: side.x2; y: side.y2 }
    }
    readonly property real e: Math.max(1, Theme.s) / 2
    Side { x1: 0; y1: root.e; x2: root.width; y2: root.e }
    Side { x1: 0; y1: root.height - root.e; x2: root.width; y2: root.height - root.e }
    Side { x1: root.e; y1: 0; x2: root.e; y2: root.height }
    Side { x1: root.width - root.e; y1: 0; x2: root.width - root.e; y2: root.height }
}
