import QtQuick

// Liste déroulante : 320 x 36 dans Settings, 220 x 48 dans les panneaux. options : [[valeur, libellé]…]
Rectangle {
    id: root
    property var options: []
    property var value
    property alias menu: list
    readonly property bool open: list.visible
    readonly property int index: options.findIndex(o => o[0] === value)
    signal picked(var value)
    property string naming: ""
    property string help: ""
    property real inset: flat ? 12 : 16                // le design décale de 2 le contenu de presque toutes les listes des panneaux
    property bool flat: false              // en-tête des dialogues : sans bord, plus serrée
    property color textColor: flat ? Theme.heading : Theme.text

    implicitWidth: 320 * Theme.s
    implicitHeight: 36 * Theme.s
    radius: flat ? Theme.radiusInner : Theme.radius
    color: flat ? Theme.field : Theme.track
    activeFocusOnTab: true
    Accessible.role: Accessible.ComboBox
    Accessible.name: naming !== "" ? naming + ", " + label.text : label.text
    Accessible.description: help
    Accessible.focusable: true
    Accessible.onPressAction: toggle()
    function toggle() { list.visible ? list.close() : list.open() }
    property bool byMouse: false
    onActiveFocusChanged: if (!activeFocus) byMouse = false
    Keys.onShortcutOverride: (e) => e.accepted = !byMouse && [Qt.Key_Space, Qt.Key_Up, Qt.Key_Down].indexOf(e.key) >= 0
    Keys.onSpacePressed: toggle()
    Keys.onReturnPressed: toggle()
    Keys.onUpPressed: if (index > 0) picked(options[index - 1][0])
    Keys.onDownPressed: if (index < options.length - 1) picked(options[index + 1][0])

    Rectangle {
        anchors.fill: parent; anchors.margins: Theme.border
        radius: Theme.radiusInner
        color: area.containsMouse ? Theme.controlHover : root.flat ? Theme.field : Theme.control
    }
    PText {
        id: label
        x: root.inset * Theme.s
        color: root.textColor
        width: parent.width - 56 * Theme.s
        elide: Text.ElideRight
        anchors.verticalCenter: parent.verticalCenter
        text: root.index >= 0 ? root.options[root.index][1] : ""
    }
    SvgIcon {
        name: root.open ? "chevron_up" : "chevron_down"
        anchors.right: parent.right; anchors.rightMargin: (root.flat ? 8 : 32 - root.inset) * Theme.s
        anchors.verticalCenter: parent.verticalCenter
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.byMouse = true; root.toggle() } }

    PMenu {
        id: list
        y: root.height + 20 * Theme.s
        width: root.width
        rowHeight: 46 * Theme.s
        edge: Theme.s
        fill: Theme.control
        corner: Theme.radius
        maxHeight: 420 * Theme.s
        closePolicy: PMenu.CloseOnPressOutsideParent | PMenu.CloseOnEscape
        items: root.options.map(o => ({ id: o[0], text: o[1], checked: o[0] === root.value, icon: o[2] }))
        onPicked: (id) => root.picked(id)
        onClosed: root.forceActiveFocus()
    }
}
