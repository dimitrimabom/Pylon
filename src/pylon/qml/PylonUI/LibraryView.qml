import QtQuick
import Pylon

// Écran « bibliothèque » : barre latérale, en-tête (fil d'Ariane, recherche, affichage) et contenu.
Item {
    id: root
    property string section: "home"      // home, videos, music, recent
    property string playingPath: ""
    property bool gridMode: true
    signal openMedia(string path)
    signal addRequested

    EntryModel { id: browseModel; mode: "browse"; Component.onCompleted: refresh() }
    EntryModel { id: musicModel; mode: "music"; Component.onCompleted: refresh() }
    EntryModel { id: recentModel; mode: "recent"; Component.onCompleted: refresh() }
    EntryModel { id: continueModel; mode: "continue"; Component.onCompleted: refresh() }
    EntryModel { id: listenModel; mode: "listen"; Component.onCompleted: refresh() }

    function browseTo(p) { section = "videos"; browseModel.open(p) }

    readonly property var active: section === "videos" ? browseModel : (section === "music" ? musicModel : recentModel)
    readonly property bool isHome: section === "home"
    readonly property string title: ({ home: "Home", videos: "Videos", music: "Music", recent: "Recent" })[section]

    onSectionChanged: { search.text = ""; browseModel.filter = ""; musicModel.filter = ""; recentModel.filter = "" }

    Rectangle { anchors.fill: parent; color: Theme.libBg }

    SideBar {
        id: side
        x: 5 * Theme.s
        y: 4 * Theme.s
        height: parent.height - 9 * Theme.s
        current: root.section
        onNavigate: (s) => root.section = s
        onAddClicked: root.addRequested()
    }

    Item {
        id: content
        x: side.x + side.width + 16 * Theme.s
        y: 0
        width: parent.width - x - 12 * Theme.s
        height: parent.height

        // --- en-tête ---
        Item {
            id: header
            width: parent.width
            height: 42 * Theme.s

            Row {
                id: nav
                spacing: 12 * Theme.s
                anchors.verticalCenter: parent.verticalCenter
                visible: root.section === "videos"
                IconButton {
                    vw: 16; vh: 16; strokeWidth: 1.2
                    strokePath: Glyphs.back
                    opacity: browseModel.canBack ? 1 : 0.35
                    onClicked: browseModel.back()
                }
                IconButton {
                    vw: 16; vh: 16; strokeWidth: 1.2
                    strokePath: Glyphs.forward
                    opacity: browseModel.canForward ? 1 : 0.35
                    onClicked: browseModel.forward()
                }
            }
            Row {
                x: nav.visible ? nav.width + 12 * Theme.s : 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6 * Theme.s
                Repeater {
                    model: root.section === "videos" ? browseModel.crumbs : [{ name: root.title, path: "" }]
                    delegate: Row {
                        spacing: 6 * Theme.s
                        Text {
                            text: modelData.name
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Theme.textPx(9)
                            font.bold: index === (root.section === "videos" ? browseModel.crumbs.length : 1) - 1
                            color: index === (root.section === "videos" ? browseModel.crumbs.length : 1) - 1 ? Theme.libBright : Theme.libText
                            MouseArea {
                                anchors.fill: parent
                                enabled: root.section === "videos"
                                cursorShape: Qt.PointingHandCursor
                                onClicked: browseModel.open(modelData.path)
                            }
                        }
                        Text {
                            visible: root.section === "videos" && index < browseModel.crumbs.length - 1
                            anchors.verticalCenter: parent.verticalCenter
                            text: "▸"
                            font.pixelSize: Theme.textPx(5)
                            color: Theme.libText
                        }
                    }
                }
            }

            // côté droit : nombre, affichage, recherche
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14 * Theme.s
                visible: !root.isHome
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.active.count + " items"
                    font.pixelSize: Theme.textPx(7.6)
                    color: Theme.libText
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    vw: 16; vh: 16; strokeWidth: 1.2
                    strokePath: root.gridMode ? Glyphs.list : Glyphs.grid
                    onClicked: root.gridMode = !root.gridMode
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 190 * Theme.s; height: 20 * Theme.s
                    radius: 4 * Theme.s
                    color: Theme.field
                    Icon {
                        x: 7 * Theme.s
                        anchors.verticalCenter: parent.verticalCenter
                        vw: 16; vh: 16; scale: 0.72
                        strokeWidth: 1.2
                        strokePath: Glyphs.search
                        color: Theme.libText
                    }
                    TextInput {
                        id: search
                        x: 24 * Theme.s
                        width: parent.width - 30 * Theme.s
                        anchors.verticalCenter: parent.verticalCenter
                        clip: true
                        color: Theme.libBright
                        font.pixelSize: Theme.textPx(7.6)
                        onTextChanged: root.active.filter = text
                        Text {
                            visible: !search.text && !search.activeFocus
                            text: "Search"
                            color: Theme.textDim
                            font: search.font
                        }
                    }
                }
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.divider; opacity: 0.6 }
        }

        // --- texte quand il n'y a rien à montrer ---
        Text {
            anchors.centerIn: body
            visible: (root.isHome ? (continueModel.count + listenModel.count === 0) : root.active.count === 0)
            horizontalAlignment: Text.AlignHCenter
            color: Theme.libText
            font.pixelSize: Theme.textPx(8.5)
            text: Library.isScanning ? "Analyse des dossiers…"
                : (!Library.hasFolders ? "Aucun dossier pour l'instant.\nClique sur « Add item » pour ajouter ton dossier de vidéos."
                : (root.isHome ? "Rien à reprendre pour l'instant.\nOuvre « Videos » pour parcourir ta bibliothèque."
                : (search.text !== "" ? "Aucun résultat." : "Ce dossier est vide.")))
        }

        Item {
            id: body
            y: header.height + 10 * Theme.s
            width: parent.width
            height: parent.height - y - 8 * Theme.s

            // --- grille / liste ---
            GridView {
                id: grid
                anchors.fill: parent
                visible: !root.isHome
                clip: true
                model: root.active
                readonly property real gap: 12 * Theme.s
                cellWidth: root.gridMode ? 185 * Theme.s + gap : 243 * Theme.s
                cellHeight: root.gridMode ? 128 * Theme.s + 14 * Theme.s : 24.5 * Theme.s
                delegate: Item {
                    width: grid.cellWidth
                    height: grid.cellHeight
                    MediaTile {
                        width: root.gridMode ? 185 * Theme.s : grid.cellWidth - 10 * Theme.s
                        grid: root.gridMode
                        name: model.name
                        kind: model.kind
                        thumb: model.thumb
                        progress: model.progress
                        current: model.path === root.playingPath
                        onActivated: model.kind === "folder" ? browseModel.open(model.path) : root.openMedia(model.path)
                    }
                }
            }

            // --- accueil : reprendre / réécouter ---
            Flickable {
                anchors.fill: parent
                visible: root.isHome
                contentHeight: homeCol.height
                clip: true
                Column {
                    id: homeCol
                    spacing: 18 * Theme.s
                    width: parent.width

                    Column {
                        visible: continueModel.count > 0
                        spacing: 9 * Theme.s
                        Text { text: "Continue Watching"; font.pixelSize: Theme.textPx(10); color: Theme.libBright }
                        ListView {
                            width: content.width; height: 128 * Theme.s
                            orientation: ListView.Horizontal
                            spacing: 12 * Theme.s
                            clip: true
                            model: continueModel
                            delegate: MediaTile {
                                name: model.name; kind: model.kind; thumb: model.thumb; progress: model.progress
                                onActivated: root.openMedia(model.path)
                            }
                        }
                    }
                    Column {
                        visible: listenModel.count > 0
                        spacing: 9 * Theme.s
                        Text { text: "Listen Again"; font.pixelSize: Theme.textPx(10); color: Theme.libBright }
                        ListView {
                            width: content.width; height: 142 * Theme.s
                            orientation: ListView.Horizontal
                            spacing: 12 * Theme.s
                            clip: true
                            model: listenModel
                            delegate: MediaTile {
                                square: true
                                name: model.name; kind: model.kind; thumb: model.thumb; progress: model.progress
                                onActivated: root.openMedia(model.path)
                            }
                        }
                    }
                }
            }
        }
    }
}
