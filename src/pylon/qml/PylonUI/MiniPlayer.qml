import QtQuick

// Mini-lecteur flottant de la bibliothèque (carte en bas à droite, comme le design).
// La vidéo elle-même est dessinée par Main.qml dans la zone `previewX/Y/W/H`.
Rectangle {
    id: root
    property string title: ""
    property string folderName: ""
    property real position: 0
    property bool playing: false
    signal toggle
    signal closeClicked
    signal dropped          // lâché après un déplacement : Main l'accroche au coin le plus proche
    // déplacement à la souris par n'importe quel endroit libre de la carte
    MouseArea {
        anchors.fill: parent
        drag.target: root
        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onReleased: root.dropped()
    }

    readonly property real previewX: 5 * Theme.s
    readonly property real previewY: 5 * Theme.s
    readonly property real previewW: width - 10 * Theme.s
    readonly property real previewH: 122 * Theme.s

    width: 228 * Theme.s
    height: 190 * Theme.s
    radius: 6 * Theme.s
    color: Theme.windowBg
    border.color: Theme.borderTop

    Rectangle {
        x: root.previewX; y: root.previewY
        width: root.previewW; height: root.previewH
        radius: 3 * Theme.s
        color: Theme.stageBg
    }

    // progression
    Rectangle {
        id: bar
        x: root.previewX
        y: root.previewY + root.previewH + 5 * Theme.s
        width: root.previewW; height: 9 * Theme.s
        radius: 4 * Theme.s
        color: Theme.track
        Rectangle {
            x: Theme.s; y: Theme.s
            height: parent.height - 2 * Theme.s
            width: Math.max(0, (parent.width - 2 * Theme.s) * root.position)
            radius: 3 * Theme.s
            color: Theme.trackFill
        }
    }

    Text {
        x: 9 * Theme.s
        y: bar.y + bar.height + 8 * Theme.s
        width: parent.width - 18 * Theme.s
        elide: Text.ElideRight
        text: root.title
        font.pixelSize: Theme.textPx(8.3)
        color: Theme.libBright
    }

    Row {
        x: 9 * Theme.s
        y: parent.height - 22 * Theme.s
        spacing: 5 * Theme.s
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            vw: 16; vh: 16; scale: 0.8
            strokeWidth: 1.2
            strokePath: Glyphs.folderBig
            color: Theme.libText
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.folderName
            font.pixelSize: Theme.textPx(7.6)
            color: Theme.libText
        }
    }

    Row {
        anchors.right: parent.right
        anchors.rightMargin: 9 * Theme.s
        y: parent.height - 22 * Theme.s
        spacing: 12 * Theme.s
        IconButton {
            vw: 8; vh: 10
            fillPath: root.playing ? Glyphs.pause : Glyphs.play
            onClicked: root.toggle()
        }
        IconButton {
            vw: 8; vh: 8
            strokePath: Glyphs.close
            onClicked: root.closeClicked()
        }
    }
}
