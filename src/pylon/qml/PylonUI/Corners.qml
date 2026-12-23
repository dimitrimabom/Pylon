import QtQuick
import QtQuick.Shapes

// Quatre coins de la couleur des barres, posés sur la vidéo pour l'arrondir sans ralentir son dessin.
Shape {
    id: root
    property real r: Theme.radiusPanel
    property bool leftSide: true           // faux : la vidéo touche le panneau de gauche, sans arrondi
    property color color: Theme.windowBg
    preferredRendererType: Shape.CurveRenderer
    component Corner: ShapePath {
        id: c
        property real cx
        property real cy
        property int dx
        property int dy
        readonly property real r: dx > 0 && !root.leftSide ? 0 : root.r
        strokeColor: "transparent"; fillColor: root.color
        startX: cx; startY: cy
        PathLine { x: c.cx + c.dx * c.r; y: c.cy }
        PathArc { x: c.cx; y: c.cy + c.dy * c.r; radiusX: c.r; radiusY: c.r
                  direction: c.dx * c.dy > 0 ? PathArc.Counterclockwise : PathArc.Clockwise }
    }
    Corner { cx: 0; cy: 0; dx: 1; dy: 1 }
    Corner { cx: root.width; cy: 0; dx: -1; dy: 1 }
    Corner { cx: 0; cy: root.height; dx: 1; dy: -1 }
    Corner { cx: root.width; cy: root.height; dx: -1; dy: -1 }
}
