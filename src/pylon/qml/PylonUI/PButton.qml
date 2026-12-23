import QtQuick

// Bouton 100 x 32. kind : "neutral" (Cancel, Browse), "save" (Save), "solid" (Next), "wide" (Advanced Options, Show Preferences).
Rectangle {
    id: root
    property string text: ""
    property string kind: "neutral"
    property string trailingIcon: ""
    property color textColor: Theme.text
    property color fill: kind === "wide" ? Theme.sheet : Theme.control
    property real textSize: Theme.fontBase
    property int weight: kind === "wide" ? Font.Normal : Font.DemiBold
    signal clicked
    readonly property real implicitContentWidth: row.implicitWidth

    implicitWidth: 100 * Theme.s
    implicitHeight: 32 * Theme.s
    radius: Theme.radiusInner
    color: kind === "solid" ? Theme.accent
         : kind === "save" ? (enabled ? Theme.accentDim : Theme.saveOff)
         : area.containsMouse ? Theme.controlHover : fill
    opacity: area.pressed ? 0.8 : 1
    activeFocusOnTab: enabled
    Keys.onShortcutOverride: (e) => e.accepted = Focus.on && Focus.isPress(e.key)
    Keys.onSpacePressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onReturnPressed: root.clicked()
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.focusable: true
    Accessible.onPressAction: root.clicked()

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10 * Theme.s
        PText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            font.pixelSize: root.textSize
            font.weight: root.weight
            color: root.kind === "solid" ? Theme.accentText
                 : root.kind === "save" ? (root.enabled ? Theme.accentOnDim : Theme.textOff)
                 : root.enabled ? root.textColor : Theme.textOff
        }
        SvgIcon { visible: root.trailingIcon !== ""; name: root.trailingIcon; color: Theme.text }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
