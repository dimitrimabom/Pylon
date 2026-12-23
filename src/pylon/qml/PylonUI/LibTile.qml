import QtQuick

// Un élément de la bibliothèque plein écran : vignette 316 × 177 (vidéo), carré de 200 (musique, dossier), ou ligne de liste.
Item {
    id: root
    property var item: ({})               // une ligne de Browser
    property string shape: "wide"         // wide, square, row
    property bool playing: false
    property bool dimmed: true            // les vignettes de l'accueil sont en pleine lumière, celles d'un dossier un peu assombries
    property bool picked: false           // son menu est ouvert
    readonly property bool row: shape === "row"
    readonly property bool file: item.kind === "video" || item.kind === "audio"
    readonly property bool audio: item.kind === "audio"
    readonly property bool cover: audio && item.thumb === ""
    signal activated
    signal menuAsked(real x, real y)

    readonly property color nameColor: playing ? Theme.accent : area.containsMouse && !row ? Theme.icoHover : item.seen ? Theme.textDim : Theme.heading

    Rectangle {
        visible: root.row && (area.containsMouse || root.picked)
        x: -5 * Theme.s; y: Theme.s; width: 400 * Theme.s; height: 40 * Theme.s
        radius: Theme.radiusInner; color: Theme.menuHover
    }
    Item {
        id: art
        y: root.row ? 5 * Theme.s : 0
        width: (root.row ? 32 : root.shape === "wide" ? 316 : 200) * Theme.s
        height: (root.row ? 32 : root.shape === "wide" ? 177.75 : 200) * Theme.s
        visible: !root.row || root.file
        Rectangle {
            anchors.fill: parent; radius: corners.r
            color: root.item.thumb !== "" ? "#000000" : root.audio ? Theme.coverBg : Theme.folderTile
        }
        Image {
            anchors.fill: parent
            source: root.item.thumb || ""
            fillMode: Image.PreserveAspectCrop; asynchronous: true
            sourceSize.height: root.row ? 96 : 480
            opacity: root.row || !root.dimmed ? 1 : 0.8
        }
        SvgIcon {
            visible: root.cover
            anchors.centerIn: parent
            name: root.row ? "music" : "cover_note"
            size: root.row ? Theme.iconSize : Math.min(parent.width, parent.height)
            color: Theme.coverNote
        }
        SvgIcon {
            visible: !root.audio && root.item.thumb === "" && !(root.row && root.playing)
            anchors.centerIn: parent
            name: root.file ? "video" : root.item.icon || ""
            size: (root.row ? 24 : 48) * Theme.s
        }
        Rectangle { visible: root.row && root.playing; anchors.fill: parent; color: Theme.playingVeil }
        SvgIcon { visible: root.row && root.playing; anchors.centerIn: parent; name: "playback"; color: Theme.accent }
        Rectangle {
            visible: root.item.progress > 0
            anchors.bottom: parent.bottom
            width: parent.width * root.item.progress; height: (root.row ? 3 : 4) * Theme.s
            color: Theme.accent
        }
        Corners { id: corners; anchors.fill: parent; r: (root.row ? 2 : 12) * Theme.s; color: root.row && (area.containsMouse || root.picked) ? Theme.menuHover : Theme.libBg }
    }
    SvgIcon { visible: root.row && !root.file; name: root.item.icon || ""; x: 4 * Theme.s; y: 9 * Theme.s }
    PText {
        x: root.row ? 42 * Theme.s : 0
        y: root.row ? Math.round(21 * Theme.s - height / 2) : Math.round(art.height + 28.25 * Theme.s - height / 2)
        width: root.row ? 346 * Theme.s : art.width
        elide: Text.ElideRight
        text: (root.row ? root.item.name : root.item.title) || ""
        font.pixelSize: root.row ? Theme.fontBase : Theme.fontTitle
        color: root.nameColor
    }
    PText {
        visible: !root.row && text !== ""
        y: Math.round(art.height + 57.25 * Theme.s - height / 2)
        width: art.width; elide: Text.ElideRight
        text: root.item.sub || ""
        font.pixelSize: Theme.fontTitle
        color: Theme.textDim
    }
    Tap {
        id: area
        x: root.row ? -5 * Theme.s : 0
        width: (root.row ? 400 * Theme.s : art.width); height: root.row ? parent.height : art.height + (root.item.sub ? 70 : 41) * Theme.s
        label: root.item.name || ""
        on: root.playing
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onTapped: root.activated()
        onContext: (x, y) => { var p = mapToItem(null, x, y); root.menuAsked(p.x / Theme.s, p.y / Theme.s) }
    }
}
