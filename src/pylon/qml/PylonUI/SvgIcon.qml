import QtQuick
import QtQuick.Window

// Icône du design. `_duo` = bicolore, réservée aux menus ; `_active` = accent ; sans suffixe = une couleur.
Image {
    property string name: ""
    property real size: Theme.iconSize
    property color color: Theme.ico
    property color accentColor: Theme.accent
    property color accentMidColor: Theme.accentMid

    width: size; height: size
    sourceSize: Qt.size(Math.round(size * Screen.devicePixelRatio), Math.round(size * Screen.devicePixelRatio))
    source: name === "" ? "" : "image://icon/" + name + "/" + Theme.hex(color) + "/" + Theme.hex(accentColor) + "/" + Theme.hex(accentMidColor)
}
