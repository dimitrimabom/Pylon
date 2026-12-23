import QtQuick
import QtQuick.Shapes

// Petit triangle plein, pointe à droite : séparateur du chemin de la bibliothèque.
Shape {
    id: root
    property color color: Theme.textDim
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: "transparent"; fillColor: root.color
        startX: 0; startY: 0
        PathLine { x: root.width; y: root.height / 2 }
        PathLine { x: 0; y: root.height }
        PathLine { x: 0; y: 0 }
    }
}
