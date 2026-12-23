import QtQuick

// Tab et Maj+Tab d'une fenêtre ou d'une boîte de dialogue (une boîte ouverte bloque les raccourcis de la fenêtre), et le cadre de l'élément visé.
Item {
    id: root
    property bool active: true
    property Item home: null               // d'où partir quand rien n'est visé
    property var before: null              // appelée d'abord ; vrai : elle rappellera `step` elle-même
    function step(forward) { if (before && before(forward)) return; go(forward) }
    function go(forward) { var w = root.Window.window, i = w ? w.activeFocusItem : null; Focus.next(i && Focus.within(i, home) ? i : home, forward) }
    Shortcut { sequence: "Tab"; enabled: root.active; onActivated: root.step(true) }
    Shortcut { sequence: "Shift+Tab"; enabled: root.active; onActivated: root.step(false) }
}
