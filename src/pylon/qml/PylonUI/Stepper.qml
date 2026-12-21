import QtQuick

// Réglage par pas : libellé, valeur, boutons − et +, remise à zéro en cliquant sur la valeur.
Item {
    id: root
    property string label: ""
    property string valueText: ""
    property int stepMs: 100
    signal step(int deltaMs)         // 0 = remise à zéro

    width: parent ? parent.width : 200
    height: 19 * Theme.s

    component Btn: Rectangle {
        property string glyph: ""
        signal tap
        width: 15 * Theme.s; height: 15 * Theme.s
        radius: 3 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        color: ma.containsMouse ? Theme.popupHover : Theme.track
        Text {
            anchors.centerIn: parent
            text: parent.glyph
            color: Theme.text
            font.pixelSize: Theme.textPx(8)
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.tap() }
    }

    Text {
        x: 4 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: Theme.text
        font.pixelSize: Theme.textPx(7.6)
    }
    Btn { id: plus; anchors.right: parent.right; glyph: "+"; onTap: root.step(root.stepMs) }
    Text {
        anchors.right: plus.left
        anchors.rightMargin: 6 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        width: 46 * Theme.s
        text: root.valueText
        color: Theme.icoHover
        font.pixelSize: Theme.textPx(7.6)
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.step(0) }
    }
    Btn { anchors.right: plus.left; anchors.rightMargin: 58 * Theme.s; glyph: "−"; onTap: root.step(-root.stepMs) }
}
