import QtQuick

// Petite question avant d'agir, ou message d'erreur (sans action : un seul bouton).
PDialog {
    id: root
    property var fn: null
    property string message: ""
    function ask(text, action, then) { title = qsTr("Are you sure?"); message = text; saveText = action; buttons = true; fn = then; open() }
    function tell(text) { title = qsTr("Something went wrong"); message = text; buttons = false; fn = null; open() }
    width: 520 * Theme.s; height: (buttons ? 190 : 150) * Theme.s
    onSaved: { var f = fn; fn = null; if (f) f() }
    PText { x: 20 * Theme.s; y: 74 * Theme.s; width: root.width - 40 * Theme.s; wrapMode: Text.WordWrap; text: root.message }
}
