import QtQuick

// Titre de section d'un panneau.
Item {
    id: root
    property string text: ""
    property real h: 52
    property real cy: 30
    width: 400 * Theme.s
    height: h * Theme.s
    PText { x: 24 * Theme.s; y: Math.round((root.cy - 1) * Theme.s - height / 2); text: root.text; font.pixelSize: Theme.fontTitle; font.weight: Font.Medium; color: Theme.heading }
}
