import QtQuick
import QtQuick.Shapes

// Volume en « coin » : 52 x 16 unités, de 6 à 16 unités de haut, rempli par un dégradé vert.
Item {
    id: root
    property real value: 0.35       // 0 à 1
    signal moved(real v)

    implicitWidth: 52 * Theme.s
    implicitHeight: 16 * Theme.s

    // piste
    Shape {
        width: 52; height: 16
        scale: Theme.s
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: Theme.volumeTrack
            PathSvg { path: "M0 5L52 0V16L0 11Z" }
        }
    }

    // partie remplie : le même coin, coupé à la valeur
    Item {
        width: root.value * 52 * Theme.s
        height: root.height
        clip: true
        Shape {
            width: 52; height: 16
            scale: Theme.s
            transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 52; y2: 0
                    GradientStop { position: 0; color: Theme.volumeFrom }
                    GradientStop { position: 1; color: Theme.volumeTo }
                }
                PathSvg { path: "M0 5L52 0V16L0 11Z" }
            }
        }
    }

    function setFrom(px) {
        root.moved(Math.max(0, Math.min(1, px / (52 * Theme.s))))
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -3 * Theme.s
        cursorShape: Qt.PointingHandCursor
        onPressed: (m) => root.setFrom(m.x + 3 * Theme.s)
        onPositionChanged: (m) => { if (pressed) root.setFrom(m.x + 3 * Theme.s) }
        onWheel: (w) => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.025 : -0.025))))
    }
}
