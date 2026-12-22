import QtQuick
import Pylon

// Écran « bibliothèque » : barre latérale, en-tête (fil d'Ariane, recherche, affichage) et contenu.
Item {
    id: root
    signal networkRequested
    property string section: "home"      // home, videos, music, recent
    property string playingPath: ""
    property bool gridMode: true
    property bool detailMode: false
    Component.onCompleted: { if (openMenu === "detail") { gridMode = false; detailMode = true }
        if (openMenu === "albums") musicModel.group = "album"; if (openMenu === "artists") musicModel.group = "artist" }
    property string sortKey: "name"
    readonly property var sortNames: ({ name: "Name", modified: "Date modified", played: "Last played", size: "Size", unwatched: "Unwatched first" })
    onSortKeyChanged: { browseModel.sortKey = sortKey; musicModel.sortKey = sortKey }
    signal openMedia(string path, var paths)
    signal addRequested

    EntryModel { id: browseModel; mode: "browse"; Component.onCompleted: refresh() }
    EntryModel { id: musicModel; mode: "music"; Component.onCompleted: refresh() }
    EntryModel { id: recentModel; mode: "recent"; Component.onCompleted: refresh() }
    EntryModel { id: playlistModel; mode: "playlists"; Component.onCompleted: refresh() }
    EntryModel { id: continueModel; mode: "continue"; Component.onCompleted: refresh() }
    EntryModel { id: listenModel; mode: "listen"; Component.onCompleted: refresh() }

    function browseTo(p) { section = "videos"; browseModel.open(p) }

    readonly property var active: section === "videos" ? browseModel : (section === "playlists" ? playlistModel : (section === "music" ? musicModel : recentModel))
    readonly property var nav: section === "playlists" ? playlistModel : (section === "music" ? musicModel : browseModel)
    readonly property bool navSection: section === "videos" || section === "playlists" || section === "music"
    readonly property bool isHome: section === "home"
    readonly property string title: ({ home: "Home", videos: "Videos", music: "Music", recent: "Recent", playlists: "Playlists" })[section]

    onSectionChanged: { search.text = ""; browseModel.filter = ""; musicModel.filter = ""; recentModel.filter = ""; playlistModel.filter = "" }

    Rectangle { anchors.fill: parent; color: Theme.libBg }

    SideBar {
        id: side
        x: 5 * Theme.s
        y: 4 * Theme.s
        height: parent.height - 9 * Theme.s
        current: root.section
        onNavigate: (s) => root.section = s
        onAddClicked: root.addRequested()
        onNetworkClicked: root.networkRequested()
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
                visible: root.navSection
                IconButton {
                    vw: 16; vh: 16; strokeWidth: 1.2
                    strokePath: Glyphs.back
                    opacity: root.nav.canBack ? 1 : 0.35
                    onClicked: root.nav.back()
                }
                IconButton {
                    vw: 16; vh: 16; strokeWidth: 1.2
                    strokePath: Glyphs.forward
                    opacity: root.nav.canForward ? 1 : 0.35
                    onClicked: root.nav.forward()
                }
            }
            Row {
                x: nav.visible ? nav.width + 12 * Theme.s : 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6 * Theme.s
                Repeater {
                    model: root.navSection ? root.nav.crumbs : [{ name: root.title, path: "" }]
                    delegate: Row {
                        spacing: 6 * Theme.s
                        Text {
                            text: modelData.name
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Theme.textPx(9)
                            font.bold: index === (root.navSection ? root.nav.crumbs.length : 1) - 1
                            color: index === (root.navSection ? root.nav.crumbs.length : 1) - 1 ? Theme.libBright : Theme.libText
                            MouseArea {
                                anchors.fill: parent
                                enabled: root.navSection
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.nav.open(modelData.path)
                            }
                        }
                        Text {
                            visible: root.navSection && index < root.nav.crumbs.length - 1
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
                    visible: root.section === "playlists" && root.nav.path === ""
                    anchors.verticalCenter: parent.verticalCenter
                    vw: 16; vh: 16; strokeWidth: 1.2
                    strokePath: Glyphs.add
                    onClicked: newPlaylist.open()
                }
                Row {
                    visible: root.section === "music"
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2 * Theme.s
                    Repeater {
                        model: [["", "Songs"], ["album", "Albums"], ["artist", "Artists"], ["genre", "Genres"]]
                        Rectangle {
                            width: tt.implicitWidth + 16 * Theme.s; height: 20 * Theme.s; radius: 4 * Theme.s
                            color: musicModel.group === modelData[0] ? Theme.popupHover : "transparent"
                            Text { id: tt; anchors.centerIn: parent; text: modelData[1]; font.pixelSize: Theme.textPx(7.6)
                                   color: musicModel.group === modelData[0] ? Theme.accent : Theme.libText }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: musicModel.group = modelData[0] }
                        }
                    }
                }
                Rectangle {
                    visible: root.section === "videos" || root.section === "music"
                    anchors.verticalCenter: parent.verticalCenter
                    width: sortText.implicitWidth + 16 * Theme.s; height: 20 * Theme.s; radius: 4 * Theme.s
                    color: sortMa.containsMouse ? Theme.popupHover : Theme.field
                    Text { id: sortText; anchors.centerIn: parent; text: "Sort: " + root.sortNames[root.sortKey]; color: Theme.libBright; font.pixelSize: Theme.textPx(7.4) }
                    MouseArea {
                        id: sortMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { var k = ["name", "modified", "played", "size", "unwatched"]; root.sortKey = k[(k.indexOf(root.sortKey) + 1) % k.length] }
                    }
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    vw: 16; vh: 16; strokeWidth: 1.2
                    strokePath: root.detailMode ? Glyphs.grid : (root.gridMode ? Glyphs.list : Glyphs.queue)
                    onClicked: {
                        if (root.gridMode) { root.gridMode = false; root.detailMode = false }
                        else if (!root.detailMode) root.detailMode = true
                        else { root.detailMode = false; root.gridMode = true }
                    }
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
                visible: !root.isHome && !root.detailMode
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
                        pinned: model.pinned
                        progress: model.progress
                        current: model.path === root.playingPath
                        onActivated: (model.kind === "folder" || model.kind === "playlist" || model.kind === "group") ? root.nav.open(model.path) : root.openMedia(model.path, root.active.mediaPaths())
                        onContextRequested: (x, y) => root.showContext(model, mapToItem(root, x, y))
                    }
                }
            }

            // --- vue détail : nom, taille, date ---
            ListView {
                id: detail
                anchors.fill: parent
                visible: !root.isHome && root.detailMode
                clip: true
                model: root.active
                header: Item {
                    width: detail.width; height: 24 * Theme.s
                    Text { x: 34 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "Name"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.4) }
                    Text { x: parent.width - 230 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "Size"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.4) }
                    Text { x: parent.width - 110 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "Modified"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.4) }
                }
                delegate: Item {
                    id: drow
                    width: detail.width; height: 26 * Theme.s
                    Rectangle { anchors.fill: parent; radius: 3 * Theme.s; color: dma.containsMouse ? Theme.popupHover : "transparent" }
                    Icon {
                        x: 6 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                        vw: 16; vh: 16; scale: 0.9; strokeWidth: 1.1; color: Theme.libText
                        strokePath: (model.kind === "folder" || model.kind === "playlist" || model.kind === "group") ? Glyphs.folderBig : (model.kind === "audio" ? Glyphs.music : Glyphs.videos)
                    }
                    Text { x: 34 * Theme.s; width: parent.width - 290 * Theme.s; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight
                           text: (model.pinned ? "★ " : "") + model.name; color: model.path === root.playingPath ? Theme.accent : Theme.libBright; font.pixelSize: Theme.textPx(7.8) }
                    Text { x: parent.width - 230 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: model.size; color: Theme.libText; font.pixelSize: Theme.textPx(7.6) }
                    Text { x: parent.width - 110 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: model.date; color: Theme.libText; font.pixelSize: Theme.textPx(7.6) }
                    MouseArea {
                        id: dma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (m) => {
                            if (m.button === Qt.RightButton) root.showContext(model, mapToItem(root, m.x, m.y))
                            else if (model.kind === "folder" || model.kind === "playlist" || model.kind === "group") root.nav.open(model.path)
                            else root.openMedia(model.path, root.active.mediaPaths())
                        }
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
                                onActivated: root.openMedia(model.path, [model.path])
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
                                onActivated: root.openMedia(model.path, [model.path])
                            }
                        }
                    }
                }
            }
        }
    }

    // --- menu clic droit : lire, ajouter à une playlist, supprimer une playlist ---
    property var ctxEntry: null
    function showContext(entry, pt) {
        var e = { kind: entry.kind, path: entry.path, name: entry.name }
        ctxEntry = e
        var items = []
        if (e.kind === "playlist") {
            items.push({ id: "del", name: "Supprimer la playlist", current: false })
        } else if (e.kind === "group") {
            return
        } else if (e.kind !== "folder") {
            items.push({ id: "play", name: "Lire", current: false })
            var pls = Library.playlists()
            for (var i = 0; i < pls.length; i++)
                items.push({ id: "pl:" + pls[i].id, name: "Ajouter à « " + pls[i].name + " »", current: false })
            items.push({ id: "new", name: "Nouvelle playlist…", current: false })
        } else {
            ctxMenu.items = [{ id: "pin", name: Library.isPinned(e.path) ? "Unpin folder" : "Pin folder", current: false }, { id: "subs", name: "Add subtitles…", current: false }]
            ctxMenu.open()
            ctxMenu.x = Math.min(pt.x, root.width - ctxMenu.width - 8)
            ctxMenu.y = Math.min(pt.y, root.height - ctxMenu.implicitHeight - 8)
            return
        }
        ctxMenu.items = items
        ctxMenu.open()
        ctxMenu.x = Math.min(pt.x, root.width - ctxMenu.width - 8)
        ctxMenu.y = Math.min(pt.y, root.height - ctxMenu.implicitHeight - 8)
    }
    PopupMenu {
        id: ctxMenu
        heading: root.ctxEntry ? root.ctxEntry.name : ""
        onPicked: (id) => {
            var e = root.ctxEntry
            if (id === "play") root.openMedia(e.path, [e.path])
            else if (id === "del") Library.deletePlaylist(parseInt(e.path.substring(3)))
            else if (id === "pin") Library.togglePin(e.path)
            else if (id === "subs") addSubs.openFor(e.path)
            else if (id === "new") newPlaylist.openWith(e.path)
            else if (id.indexOf("pl:") === 0) Library.addToPlaylist(parseInt(id.substring(3)), e.path)
        }
    }
    Timer { running: openMenu === "newpl"; interval: 1500; onTriggered: newPlaylist.open() }
    Timer { running: openMenu === "subs"; interval: 1500; onTriggered: addSubs.openFor(Library.folders()[0] + "/Shows/The Wand/S01") }
    AddSubtitlesDialog { id: addSubs }
    NewPlaylistDialog { id: newPlaylist; function openWith(p) { open(); files = [p] } }
}
