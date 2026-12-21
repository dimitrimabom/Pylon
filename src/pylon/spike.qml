import QtQuick
import QtQuick.Window
import Pylon 1.0

Window {
    id: win
    width: 1000
    height: 600
    visible: true
    color: "#1b1b1b"
    title: "Pylon – test vidéo"

    VideoItem {
        anchors.fill: parent
    }

    // Barre de contrôles SUPERPOSÉE à la vidéo : c'est ce qu'on veut prouver.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 48
        color: "#d9111111"

        Rectangle {
            id: pill
            x: 17; y: 15
            width: 32; height: 17; radius: 3
            color: "#38BDF8"
            MouseArea { anchors.fill: parent; onClicked: player.toggle() }
        }
        Text {
            x: 70; anchors.verticalCenter: parent.verticalCenter
            color: "#999999"; font.pixelSize: 12
            text: "Superposition OK – clique sur la pastille pour lecture/pause"
        }
    }
}
