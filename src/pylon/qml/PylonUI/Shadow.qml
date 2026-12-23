import QtQuick
import QtQuick.Effects

// Ombre des menus : décalée de 8 vers le bas, étalée sur une quinzaine de pixels.
RectangularShadow {
    property Item of: parent
    anchors.fill: of
    z: -1
    offset.y: 8 * Theme.s
    blur: 24 * Theme.s
    radius: Theme.radius
    color: Theme.shadow
}
