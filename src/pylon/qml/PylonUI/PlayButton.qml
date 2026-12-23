import QtQuick

// Bouton lecture/pause : pastille de 54 x 28 à la couleur d'accent.
Rectangle {
    id: root
    property bool playing: false
    signal clicked

    width: 54 * Theme.s; height: 28 * Theme.s
    radius: Theme.radius
    color: area.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent
    opacity: area.pressed ? 0.8 : 1

    SvgIcon {
        x: (parent.width - width) / 2 + (root.playing ? 0 : Theme.s)
        y: (parent.height - height) / 2
        name: root.playing ? "pause" : "play"
        color: Theme.accentText
    }
    Tap {
        id: area
        anchors.fill: parent
        ringIn: false
        label: root.playing ? qsTr("Pause") : qsTr("Play")
        onTapped: root.clicked()
    }
}
