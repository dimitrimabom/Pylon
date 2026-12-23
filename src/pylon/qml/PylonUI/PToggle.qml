import QtQuick

// Interrupteur 68 x 32 : ON à gauche et pastille accent à droite ; OFF inversé et gris.
Rectangle {
    id: root
    property bool checked: false
    signal toggled(bool value)
    property string naming: ""
    property string help: ""

    implicitWidth: 68 * Theme.s
    implicitHeight: 32 * Theme.s
    radius: Theme.radius
    color: Theme.track
    activeFocusOnTab: true
    Keys.onShortcutOverride: (e) => e.accepted = e.key === Qt.Key_Space
    Keys.onSpacePressed: root.toggled(!root.checked)
    Accessible.role: Accessible.CheckBox
    Accessible.name: naming
    Accessible.description: help
    Accessible.focusable: true
    Accessible.checkable: true
    Accessible.onToggleAction: root.toggled(!root.checked)
    Accessible.onPressAction: root.toggled(!root.checked)
    Accessible.checked: checked

    Rectangle {
        x: (root.checked ? 3 : 32) * Theme.s; y: 3 * Theme.s
        width: 33 * Theme.s; height: 26 * Theme.s
        radius: 3 * Theme.s
        color: root.checked ? Theme.accentDim : Theme.control
        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
        PText {
            anchors.centerIn: parent
            text: root.checked ? qsTr("ON") : qsTr("OFF")
            font.pixelSize: Theme.fontSmall
            color: root.checked ? Theme.accentOnDim : Theme.textDim
        }
    }
    Rectangle {
        x: (root.checked ? 39 : 3) * Theme.s; y: 3 * Theme.s
        width: 26 * Theme.s; height: 26 * Theme.s
        radius: 3 * Theme.s
        color: root.checked ? Theme.accentMid : Theme.knobOff
        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled(!root.checked) }
}
