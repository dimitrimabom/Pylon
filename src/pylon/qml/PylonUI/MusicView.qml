import QtQuick
import QtQuick.Effects

// Mode musique : la pochette au centre, la même image floutée derrière, le titre et l'artiste dessous.
// L'élément couvre toute la fenêtre ; les barres et les panneaux, un peu transparents, passent devant.
Item {
    id: root
    property var art: ({})                // Preview.cover : cover, back, shade, title, artist
    property string title: ""
    property real leftRoom: 0             // largeur prise par le panneau de gauche

    // la zone entre les deux barres garde ses mesures quand elles se cachent : la pochette ne bouge pas
    readonly property real k: (height / Theme.s - 94) / 986
    readonly property real room: width - leftRoom
    readonly property real side: Math.min(737.5 * k * Theme.s, room - 80 * Theme.s)
    // centrée dans la fenêtre, ou dans la place libre si le panneau la toucherait
    readonly property real midX: (width - side) / 2 >= leftRoom + 20 * Theme.s ? width / 2 : leftRoom + room / 2
    readonly property bool bare: art.cover === ""          // pas de pochette dans le fichier
    clip: true

    Rectangle { anchors.fill: parent; color: root.bare ? Theme.coverBg : "#000000" }
    Image {
        visible: !root.bare
        width: Math.max(parent.width, parent.height) * 1.01; height: width
        anchors.centerIn: parent
        source: root.art.back || ""
        asynchronous: true; retainWhileLoading: true
    }
    Rectangle { anchors.fill: parent; color: "#000000"; opacity: root.bare ? 0.35 : root.art.shade || 0 }

    Item {
        id: frame
        readonly property real ratio: pic.implicitHeight > 0 && !root.bare ? pic.implicitWidth / pic.implicitHeight : 1
        width: ratio >= 1 ? root.side : root.side * ratio
        height: ratio >= 1 ? root.side / ratio : root.side
        x: root.midX - width / 2
        y: (40 + 442.25 * root.k) * Theme.s - height / 2
        Image {
            id: pic
            anchors.fill: parent
            visible: false
            source: root.art.cover || ""
            asynchronous: true; retainWhileLoading: true
            mipmap: true
        }
        Rectangle { id: hole; anchors.fill: parent; radius: Theme.radiusCover; visible: false; layer.enabled: true }
        MultiEffect {
            anchors.fill: parent
            visible: !root.bare && pic.status === Image.Ready
            source: pic
            maskEnabled: true; maskSource: hole
            maskThresholdMin: 0.5; maskSpreadAtMin: 1
        }
        Rectangle {
            visible: root.bare
            anchors.fill: parent; radius: Theme.radiusCover; color: Theme.coverBg
            SvgIcon { anchors.centerIn: parent; name: "cover_note"; size: parent.width; color: Theme.coverNote }
        }
    }
    PText {
        width: Math.min(implicitWidth, root.room - 80 * Theme.s)
        x: Math.floor(root.midX - width / 2 - Theme.s / 2)
        y: Math.round((40 + 897 * root.k) * Theme.s - height / 2)
        elide: Text.ElideRight
        text: root.title
        color: Theme.trackTitle
        font.pixelSize: Theme.fontTrack; font.weight: Font.Medium
    }
}
