import QtQuick

// « New Profile » : un nom pour l'aspect et la disposition en cours.
PDialog {
    id: root
    property var taken: []                    // noms déjà pris
    readonly property string name: field.text.trim()
    signal created(string name)
    title: qsTr("New Profile")
    width: 520 * Theme.s; height: 230 * Theme.s
    canSave: name !== "" && taken.indexOf(name) < 0
    function start(names) { taken = names; field.text = ""; open() }
    onOpened: field.focusInput()
    onSaved: root.created(root.name)
    PText { x: 20 * Theme.s; y: Math.round(82 * Theme.s - height / 2); color: Theme.textDim
            text: taken.indexOf(root.name) >= 0 ? qsTr("This name is already used.") : qsTr("Saves the current player layout, theme and color under this name.") }
    PTextField { id: field; x: 20 * Theme.s; y: 107 * Theme.s; width: 480 * Theme.s; height: 37 * Theme.s; placeholder: qsTr("e.g., Movies"); onAccepted: if (root.canSave) { root.saved(); root.close() } }
}
