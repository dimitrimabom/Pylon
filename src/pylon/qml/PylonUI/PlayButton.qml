import QtQuick

// Bouton lecture/pause : pastille à la couleur d'accent, 32 x 17 unités.
Item {
    id: root
    property bool playing: false
    signal clicked

    implicitWidth: 32 * Theme.s
    implicitHeight: 17 * Theme.s

    Rectangle {
        anchors.fill: parent
        radius: 3 * Theme.s
        color: Theme.accent
        opacity: area.pressed ? 0.8 : (area.containsMouse ? 0.92 : 1)
    }
    Icon {
        anchors.centerIn: parent
        vw: 8; vh: 9
        visible: !root.playing
        fillPath: Glyphs.play
        color: Theme.accentText
    }
    Icon {
        anchors.centerIn: parent
        vw: 8; vh: 9
        visible: root.playing
        fillPath: Glyphs.pause
        color: Theme.accentText
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
