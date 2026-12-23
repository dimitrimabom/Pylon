import QtQuick
import QtQuick.Shapes

// Dessine une icône SVG à l'échelle du design. `strokePath` = tracé, `fillPath` = plein.
Item {
    id: root
    property real vw: 10          // largeur en unités design
    property real vh: 10          // hauteur en unités design
    property string strokePath: ""
    property string fillPath: ""
    property string strokePath2: ""   // second tracé (ex. onde du haut-parleur)
    property color color: Theme.ico
    property real strokeWidth: 1

    implicitWidth: vw * Theme.u
    implicitHeight: vh * Theme.u

    Shape {
        width: root.vw
        height: root.vh
        scale: Theme.u
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.strokePath !== "" ? root.color : "transparent"
            strokeWidth: root.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.strokePath !== "" ? root.strokePath : "M0 0" }
        }
        ShapePath {
            strokeColor: root.strokePath2 !== "" ? root.color : "transparent"
            strokeWidth: root.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: root.strokePath2 !== "" ? root.strokePath2 : "M0 0" }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: root.fillPath !== "" ? root.color : "transparent"
            PathSvg { path: root.fillPath !== "" ? root.fillPath : "M0 0" }
        }
    }
}
