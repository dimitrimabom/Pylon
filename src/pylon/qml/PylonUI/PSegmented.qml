import QtQuick

// Choix exclusif dans une rangée (320 x 36 dans Settings, 360 x 44 dans les panneaux). options : [[valeur, libellé]…]
Rectangle {
    id: root
    property var options: []
    property var value
    signal picked(var value)
    property string naming: ""
    property string help: ""
    Accessible.role: Accessible.ComboBox
    Accessible.name: naming + ", " + ((options.find(o => o[0] === value) || [])[1] || "")
    Accessible.description: help
    Accessible.focusable: true

    implicitWidth: 320 * Theme.s
    implicitHeight: 36 * Theme.s
    radius: Theme.radius
    color: Theme.track
    activeFocusOnTab: true
    function step(d) {
        var i = options.findIndex(o => o[0] === value) + d
        if (i >= 0 && i < options.length) picked(options[i][0])
    }
    Keys.onShortcutOverride: (e) => e.accepted = e.key === Qt.Key_Left || e.key === Qt.Key_Right
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)

    Row {
        x: Theme.border; y: Theme.border
        spacing: Theme.border
        Repeater {
            model: root.options
            delegate: Rectangle {
                required property var modelData
                readonly property bool current: modelData[0] === root.value
                width: (root.width - Theme.border * (root.options.length + 1)) / root.options.length
                height: root.height - 2 * Theme.border
                radius: Theme.radiusInner
                color: current ? Theme.accentDim : (area.containsMouse ? Theme.controlHover : Theme.control)
                PText { anchors.centerIn: parent; text: parent.modelData[1]; color: parent.current ? Theme.accentOnDim : Theme.textDim }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(parent.modelData[0]) }
            }
        }
    }
}
