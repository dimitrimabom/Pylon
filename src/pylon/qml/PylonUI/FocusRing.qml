import QtQuick
import Pylon

// Cadre de l'élément visé au clavier. Il se pose sur l'élément lui-même : il suit donc ses déplacements et passe dans les boîtes de dialogue.
Rectangle {
    id: root
    readonly property Item target: Focus.shown ? Focus.item.frame || Focus.item : null
    readonly property real out: target && target.ringIn === true ? 0 : 3 * Theme.s
    parent: target
    visible: target !== null
    z: 1000
    x: -out; y: -out
    width: target ? target.width + 2 * out : 0; height: target ? target.height + 2 * out : 0
    radius: Theme.radius + out
    color: "transparent"
    border { width: Math.max(2, 2 * Theme.s); color: Theme.focusRing }
}
