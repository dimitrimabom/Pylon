import QtQuick

// Zone à cliquer, à la souris comme au clavier : Tab y va, Espace ou Entrée clique, la touche Menu fait un clic droit,
// les flèches passent à la voisine dans une liste (voir Focus). `label` est lu par les lecteurs d'écran.
MouseArea {
    id: root
    property string label: ""
    property int role: Accessible.Button
    property bool on: false                // choix en cours
    property bool ringIn: true
    property bool byKey: false
    signal tapped
    signal context(real x, real y)

    function press() { byKey = true; tapped(); byKey = false }
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: (m) => { if (m.button === Qt.LeftButton) tapped(); else if (m.button === Qt.RightButton) context(m.x, m.y) }
    activeFocusOnTab: true
    Keys.onShortcutOverride: (e) => e.accepted = Focus.on && (Focus.isPress(e.key) || (Focus.isArrow(e.key) && e.modifiers === Qt.NoModifier && Focus.neighbour(root, e.key) !== null))
    Keys.onPressed: (e) => {
        if (Focus.isPress(e.key)) { if (!e.isAutoRepeat) press() }
        else if (e.key === Qt.Key_Menu || (e.key === Qt.Key_F10 && e.modifiers & Qt.ShiftModifier)) context(width / 2, height / 2)
        else if (Focus.isArrow(e.key) && e.modifiers === Qt.NoModifier) { var n = Focus.neighbour(root, e.key); if (!n) return; Focus.go(n) }
        else return
        e.accepted = true
    }
    Accessible.role: role
    Accessible.name: label
    Accessible.focusable: true
    Accessible.checkable: role === Accessible.RadioButton
    Accessible.checked: on
    Accessible.selected: on
    Accessible.onPressAction: press()
}
