import QtQuick
import QtQuick.Controls.Basic
import Pylon

// Bibliothèque à côté de la vidéo : rail d'icônes (50) puis panneau (377). La vidéo se rétrécit pour lui faire place.
Item {
    id: root
    property bool shown: false
    property string playingPath: ""
    property bool music: false                     // la pochette floutée passe dessous
    property alias browser: nav
    readonly property bool busy: pop.visible || field.editing      // un menu ou la recherche garde le clavier
    readonly property bool searching: search.visible
    signal closeRequested                          // retour sans historique
    signal act(string what, var a, var b)          // voir LibMenu
    signal dropped(real x, real y, var paths)      // lignes glissées puis lâchées hors du panneau (coordonnées de la fenêtre)

    width: 427 * Theme.s
    visible: shown

    Browser { id: nav; live: root.shown; sortKey: Settings.data.libSort }
    function open(place) { closeSearch(); if (place !== "") nav.start(place) }
    function closeSearch() { search.visible = false; field.text = ""; field.leave() }
    function back() { if (!nav.back()) root.closeRequested() }
    function toggleSearch() { if (search.visible) closeSearch(); else { search.visible = true; field.focusInput() } }
    Connections { target: nav; function onPlaceChanged() { root.closeSearch(); list.contentY = 0 } }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: (w) => w.accepted = true }

    // --- rail ---
    Rectangle {
        width: 50 * Theme.s; height: parent.height; color: Theme.sideBg
        readonly property bool roams: true
        component Rail: BarButton {
            property int row: 0
            property string place: ""
            readonly property bool here: nav.section === place && place !== ""
            cx: 25; cy: 24 + 46 * row
            active: here && nav.place === place
            onClicked: nav.go(place)
        }
        Rail { row: 0; place: "home"; name: here ? (active ? "home_active" : "home_selected") : "home"; label: qsTr("Home") }
        Rail { row: 1; place: "videos"; name: here ? (active ? "videos_active" : "videos_selected") : "videos"; label: qsTr("Videos") }
        Rail { row: 2; place: "music"; name: here ? (active ? "songs_active" : "songs_selected") : "songs"; label: qsTr("Music") }
        Rail { row: 3; place: "network"; name: here ? "streaming_active" : "streaming"; label: qsTr("Network") }
        Rail { row: 4; place: "playlists"; name: here ? "playlist_active" : "playlist"; label: qsTr("Playlists") }
        Rail { row: 5; place: "recent"; name: "recent"; label: qsTr("Recent") }
        BarButton { cx: 25; cy: 24 + 46 * 6; name: "add"; label: qsTr("Add item"); onClicked: root.act("addFolder", null, null) }
    }

    // --- panneau ---
    Rectangle {
        id: panel
        x: 50 * Theme.s; width: 377 * Theme.s; height: parent.height; color: root.music ? Theme.panelBg : Theme.compactBg
        TapHandler { acceptedButtons: Qt.BackButton; onTapped: root.back() }
        TapHandler { acceptedButtons: Qt.ForwardButton; onTapped: nav.forward() }

        BarButton { cx: 32; cy: 32; name: "arrow_left"; label: qsTr("Back"); onClicked: root.back() }
        BarButton { cx: 68; cy: 32; name: "arrow_right"; label: qsTr("Forward"); enabled: nav.canForward; tint: nav.canForward ? Theme.ico : Theme.icoOff; onClicked: nav.forward() }
        Row {
            id: trail
            readonly property var all: nav.crumbs
            readonly property var shown: all.length > 2 ? [{ name: "...", place: all[all.length - 3].place }].concat(all.slice(-2)) : all
            readonly property real room: (all.length > 2 ? 166 : 188) * Theme.s
            x: 90 * Theme.s; y: Math.round(31 * Theme.s - height / 2)       // les titres du design sont posés 1 px plus haut que les lignes
            Repeater {
                model: trail.shown
                Row {
                    id: crumb
                    required property var modelData
                    required property int index
                    readonly property bool last: index === trail.shown.length - 1
                    PText {
                        text: crumb.modelData.name
                        font.pixelSize: Theme.fontTitle
                        width: Math.min(implicitWidth, crumb.modelData.name === "..." ? implicitWidth : trail.shown.length > 1 ? trail.room / 2 : trail.room)
                        elide: Text.ElideRight
                        color: crumbArea.containsMouse && !crumb.last ? Theme.icoHover : crumb.last || crumb.modelData.name === "..." ? Theme.crumbNow : Theme.text
                        Tap { id: crumbArea; anchors.fill: parent; enabled: !crumb.last; label: crumb.modelData.name; onTapped: nav.go(crumb.modelData.place) }
                    }
                    Item {
                        visible: !crumb.last
                        width: 20 * Theme.s; height: parent.height
                        Triangle { x: 8 * Theme.s; y: Math.round(parent.height / 2 - height / 2); width: 6 * Theme.s; height: 7 * Theme.s; color: Theme.crumbMark }
                    }
                }
            }
        }
        BarButton { cx: 309; cy: 32; name: "more"; tint: Theme.textDim; label: qsTr("Folder menu"); onClicked: pop.placeMenu(nav.place, nav.title, 200, 92) }
        BarButton { cx: 345; cy: 32; name: "open"; tint: Theme.textDim; label: qsTr("Open in the library"); onClicked: root.act("full", nav.place, false) }

        PText { visible: !search.visible; x: 20 * Theme.s; y: Math.round(76 * Theme.s - height / 2); color: Theme.textDim; text: pop.countText(nav.count) }
        PTextField {
            id: field
            visible: search.visible
            x: 10 * Theme.s; y: 61 * Theme.s; width: 235 * Theme.s; height: 30 * Theme.s
            bordered: false; fill: Theme.windowBg; inset: 10 * Theme.s; placeholder: qsTr("Search"); holdEscape: true
            onTextChanged: nav.filter = text.trim()
            onEscaped: root.closeSearch()
            onAccepted: leave()
        }
        BarButton {
            cx: 273; cy: 76; name: "sort"; tint: Theme.textDim; label: qsTr("Sort"); onClicked: pop.sortMenu(70, 138)
            Rectangle { visible: nav.customSort; x: 22 * Theme.s; y: -Theme.s; width: 4 * Theme.s; height: width; radius: width / 2; color: Theme.accent }
        }
        BarButton { cx: 309; cy: 76; name: "list"; tint: Theme.textDim; label: qsTr("View"); onClicked: pop.viewMenu(110, 138, false) }
        BarButton { cx: 345; cy: 76; name: "search"; active: search.visible; tint: Theme.textDim; label: search.visible ? qsTr("Close the search") : qsTr("Search"); onClicked: root.toggleSearch() }
        Item { id: search; visible: false }
        Rectangle { x: 20 * Theme.s; y: 104 * Theme.s; width: 337 * Theme.s; height: Theme.border; color: Theme.panelRule }

        PText {
            visible: list.count === 0 || (list.count === 1 && nav.count === 0 && nav.place.indexOf("pl:") === 0)
            x: 20 * Theme.s; y: Math.round((list.count === 0 ? 141 : 183) * Theme.s - height / 2); width: 337 * Theme.s; wrapMode: Text.WordWrap; color: Theme.textFaint
            text: nav.filter !== "" ? qsTr("No results") : nav.place === "home" ? qsTr("What you play will show up here") : nav.section === "recent" ? qsTr("Nothing played yet") : qsTr("Empty")
        }
        ListView {
            id: list
            readonly property bool roams: true
            y: 120 * Theme.s; width: parent.width; height: parent.height - y
            clip: true; boundsBehavior: Flickable.StopAtBounds
            acceptedButtons: Qt.NoButton           // la souris glisse les lignes vers la file ; la molette fait défiler
            model: nav
            delegate: Item {
                id: row
                required property string kind
                required property string name
                required property string path
                required property string icon
                required property string thumb
                required property real progress
                required property bool bright
                required property bool first
                readonly property bool head: kind === "head"
                readonly property bool file: kind === "video" || kind === "audio"
                readonly property real mid: (head && !first ? 41 : 21) * Theme.s
                width: list.width
                height: head ? mid + 26 * Theme.s : 42 * Theme.s

                Rectangle {
                    visible: area.containsMouse || (pop.about === row.path && pop.visible && row.path !== "")
                    x: 12 * Theme.s; y: row.mid - height / 2; width: 353 * Theme.s; height: 40 * Theme.s
                    radius: Theme.radiusInner; color: Theme.menuHover
                }
                SvgIcon { visible: !row.head && row.icon !== ""; name: row.icon; x: 24 * Theme.s; y: row.mid - height / 2; color: row.kind === "add" ? Theme.textDim : Theme.ico }
                Rectangle {
                    visible: row.file
                    x: 20 * Theme.s; y: row.mid - height / 2; width: 32 * Theme.s; height: width
                    color: row.thumb !== "" ? "#000000" : row.kind === "audio" ? Theme.musicBg : Theme.tileBg
                    SvgIcon { visible: row.thumb === ""; anchors.centerIn: parent; name: row.kind === "audio" ? "music" : "video"; color: row.kind === "audio" ? Theme.musicFg : Theme.ico }
                    Image { anchors.fill: parent; source: row.thumb; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.height: 96 }
                    Rectangle { visible: row.progress > 0; anchors.bottom: parent.bottom; width: parent.width * row.progress; height: 3 * Theme.s; color: Theme.accent }
                }
                PText {
                    x: (row.head ? 20 : 62) * Theme.s; y: Math.round(row.mid - height / 2 - (row.head ? Theme.s : 0))
                    width: (row.head ? 310 : 296) * Theme.s; elide: Text.ElideRight
                    text: row.name
                    font.pixelSize: row.head ? Theme.fontTitle : Theme.fontBase
                    color: row.file && row.path === root.playingPath ? Theme.accent : row.head ? Theme.heading : row.bright ? Theme.fileNew : Theme.textDim
                }
                SvgIcon { visible: row.head; name: "chevron_right"; x: 345 * Theme.s - width / 2; y: row.mid - height / 2 }
                Tap {
                    id: area
                    anchors.fill: parent; anchors.topMargin: row.mid - 21 * Theme.s
                    preventStealing: true
                    label: row.name; on: row.file && row.path === root.playingPath
                    cursorShape: ghost.visible ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    property point from
                    property bool moved: false
                    onPressed: (m) => { from = Qt.point(m.x, m.y); moved = false }
                    onPositionChanged: (m) => {
                        if (!(pressedButtons & Qt.LeftButton)) return
                        if (!moved && Math.abs(m.x - from.x) + Math.abs(m.y - from.y) > 10 && row.kind !== "head" && row.kind !== "add") {
                            var l = nav.pathsOf(row.kind, row.path)
                            if (!l.length) return
                            moved = true; ghost.paths = l; ghost.text = l.length > 1 ? row.name + " (" + l.length + ")" : row.name; ghost.visible = true
                        }
                        if (moved) { var p = mapToItem(root, m.x, m.y); ghost.x = p.x + 12 * Theme.s; ghost.y = p.y + 8 * Theme.s }
                    }
                    onReleased: (m) => {
                        if (!moved) return
                        ghost.visible = false
                        var p = mapToItem(root, m.x, m.y)
                        if (p.x > root.width) { var w = mapToItem(null, m.x, m.y); root.dropped(w.x, w.y, ghost.paths) }
                    }
                    onCanceled: { moved = false; ghost.visible = false }
                    onTapped: if (byKey || !moved) pop.activate(row.kind, row.path)
                    onContext: (x, y) => {
                        var p = mapToItem(null, x, y)
                        pop.rowMenu(row.kind, row.path, row.name, p.x / Theme.s, p.y / Theme.s)
                    }
                }
            }
        }
    }

    // étiquette qui suit la souris pendant un glisser
    Rectangle {
        id: ghost
        property var paths: []
        property alias text: ghostText.text
        visible: false; z: 5
        width: Math.min(260 * Theme.s, ghostText.implicitWidth + 24 * Theme.s); height: 34 * Theme.s
        radius: Theme.radius; color: Theme.menuBg
        PText { id: ghostText; x: 12 * Theme.s; width: parent.width - 24 * Theme.s; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight }
    }

    readonly property alias menu: pop
    LibMenu {
        id: pop
        nav: nav
        onAct: (what, a, b) => root.act(what, a, b)
        onViewPicked: (grid) => { if (grid) root.act("full", nav.place, true) }
    }
}
