import QtQuick

// Champ qui montre une valeur : Entrée ou quitter le champ l'envoie, Échap l'abandonne, puis il réaffiche la valeur retenue.
PTextField {
    id: root
    property string value: ""
    signal edited(string text)
    holdEscape: true
    Component.onCompleted: text = value
    onValueChanged: if (!editing) text = value
    onAccepted: leave()
    onEscaped: { text = value; leave() }
    onEditingChanged: if (!editing) { var t = text; if (t !== value) edited(t); text = value }
}
