import QtQuick

// Une entrée de la bibliothèque : vignette (ou icône) + nom.
// grid = vignette 16:9 au-dessus du nom ; sinon petite vignette à gauche (mode liste).
Item {
    id: root
    property string name
    property string kind: "video"       // folder, video, audio
    property string thumb: ""
    property real progress: 0
    property bool pinned: false
    property bool grid: true
    property bool square: false         // pochette carrée (musique, accueil)
    property bool current: false
    signal activated
    signal contextRequested(real x, real y)

    readonly property real tileW: 185 * Theme.s
    readonly property real tileH: (square ? 117 : 104) * Theme.s
    implicitWidth: grid ? (square ? 117 : 185) * Theme.s : 140 * Theme.s
    implicitHeight: grid ? tileH + 24 * Theme.s : 24.5 * Theme.s

    Rectangle {
        id: art
        width: root.grid ? (root.square ? 117 : 185) * Theme.s : 19 * Theme.s
        height: root.grid ? root.tileH : 19 * Theme.s
        radius: (root.grid ? 5 : 2) * Theme.s
        color: root.kind === "audio" ? Theme.musicBg : (root.thumb === "" ? Theme.tileBg : "#000000")
        clip: true

        Image {
            anchors.fill: parent
            visible: root.thumb !== ""
            source: root.thumb
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: true
            sourceSize.width: 480
        }
        Icon {
            visible: root.thumb === ""
            anchors.centerIn: parent
            vw: 16; vh: 16
            scale: root.grid ? 2.4 : 0.8
            strokeWidth: 1
            strokePath: (root.kind === "folder" || root.kind === "playlist" || root.kind === "group") ? (root.kind === "playlist" ? Glyphs.playlists : (root.kind === "group" ? Glyphs.music : Glyphs.folderBig)) : (root.kind === "audio" ? Glyphs.music : Glyphs.videos)
            color: root.kind === "audio" ? Theme.musicFg : Theme.libText
        }
        Text { visible: root.pinned; anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 4 * Theme.s; text: "★"; color: Theme.accent; font.pixelSize: Theme.textPx(root.grid ? 9 : 7) }
        Rectangle {
            visible: root.progress > 0
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            height: (root.grid ? 2 : 1.5) * Theme.s
            width: parent.width * root.progress
            color: Theme.accent
        }
    }

    Text {
        x: root.grid ? 0 : 25 * Theme.s
        y: root.grid ? art.height + 7 * Theme.s : 0
        width: root.width - x
        height: root.grid ? 14 * Theme.s : art.height
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: root.name
        font.pixelSize: Theme.textPx(7.8)
        color: root.current || area.containsMouse ? Theme.accent : Theme.libBright
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (m) => m.button === Qt.RightButton ? root.contextRequested(m.x, m.y) : root.activated()
    }
}
