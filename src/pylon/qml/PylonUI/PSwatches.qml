import QtQuick

// Choix de la couleur d'accent : carrés de 20, le choix courant sur fond accent assombri.
Rectangle {
    id: root
    property var colors: Theme.accents
    property color value: Theme.accent
    signal picked(string value)
    property string naming: ""
    function step(d) { var i = colors.findIndex(c => Qt.colorEqual(value, c.value)) + d; if (i >= 0 && i < colors.length) picked(colors[i].value) }
    activeFocusOnTab: true
    Keys.onShortcutOverride: (e) => e.accepted = e.key === Qt.Key_Left || e.key === Qt.Key_Right
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    Accessible.role: Accessible.ComboBox
    Accessible.name: naming + ", " + ((colors.find(c => Qt.colorEqual(value, c.value)) || {}).name || value)
    Accessible.focusable: true
    readonly property real cell: 32 * Theme.s

    implicitWidth: 320 * Theme.s
    implicitHeight: 36 * Theme.s
    radius: Theme.radius
    color: Theme.track

    Repeater {
        model: root.colors
        delegate: Rectangle {
            required property var modelData
            required property int index
            readonly property bool current: Qt.colorEqual(root.value, modelData.value)
            x: Theme.border + index * (root.width - 2 * Theme.border - root.cell) / Math.max(1, root.colors.length - 1)
            y: Theme.border
            width: root.cell; height: root.cell
            radius: Theme.radiusInner
            color: current ? Theme.accentDim : "transparent"
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.name
            Accessible.checked: current
            Accessible.onPressAction: root.picked(modelData.value)
            Rectangle {
                anchors.centerIn: parent
                width: 20 * Theme.s; height: width
                color: parent.modelData.value
                opacity: parent.current || area.containsMouse ? 1 : 0.7
            }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(parent.modelData.value) }
        }
    }
}
