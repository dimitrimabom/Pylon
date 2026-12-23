import QtQuick
import Pylon

// Bibliothèque plein écran : colonne de navigation, barre d'outils, puis vignettes ou liste. Cotes en unités du design, depuis le coin de la fenêtre.
Item {
    id: root
    property string playingPath: ""
    property real footRoom: 0             // place prise en bas par le mini-lecteur : la fin de la liste défile au-dessus
    property bool canLeave: false         // un média est ouvert : « retour » y ramène quand l'historique est vide
    property alias browser: nav
    readonly property alias menu: pop
    readonly property bool grid: Settings.data.libView !== "list"
    readonly property bool typing: field.editing
    signal act(string what, var a, var b) // voir LibMenu
    signal leave

    Browser { id: nav; full: true; live: root.visible; sortKey: Settings.data.libSort }
    function open(place) { nav.go(place) }
    function back() { if (!nav.back() && canLeave) leave() }
    function clearSearch() { field.text = ""; field.leave() }

    readonly property real unit: width / Theme.s
    readonly property real room: unit - 257                                            // de 237 à 20 du bord droit

    Rectangle { anchors.fill: parent; color: Theme.libBg }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: field.leave(); onWheel: (w) => w.accepted = true
                onClicked: (m) => { if (m.button === Qt.BackButton) root.back(); else if (m.button === Qt.ForwardButton) nav.forward() } }

    // --- navigation ---
    Rectangle {
        x: 8 * Theme.s; y: 48 * Theme.s - root.y; width: 201 * Theme.s; height: root.height + root.y - 56 * Theme.s
        radius: Theme.radius; color: Theme.sideBg
        readonly property bool roams: true
        component Entry: Item {
            id: entry
            property int row: 0
            property string place: ""
            property string text: ""
            property string icon: ""
            property real nudge: 0
            property bool marks: true            // icônes « _active » et « _selected »
            readonly property bool here: place !== "" && nav.section === place
            readonly property bool active: here && nav.place === place
            signal clicked
            y: (5 + 46 * row) * Theme.s; width: parent.width; height: 46 * Theme.s
            SvgIcon {
                x: 19 * Theme.s; y: 11 * Theme.s
                name: entry.icon + (entry.active && entry.marks ? "_active" : entry.here && entry.marks ? "_selected" : "")
                color: entry.active ? Theme.accent : ea.containsMouse ? Theme.icoHover : Theme.ico
            }
            PText {
                x: (54 + entry.nudge) * Theme.s; y: Math.round(23 * Theme.s - height / 2)
                text: entry.text
                color: entry.active ? Theme.title : ea.containsMouse ? Theme.icoHover : Theme.text
            }
            Tap { id: ea; anchors.fill: parent; label: entry.text; on: entry.active; onTapped: { field.leave(); if (entry.place !== "") nav.go(entry.place); entry.clicked() } }
        }
        Entry { row: 0; place: "home"; text: qsTr("Home"); icon: "home" }
        Entry { row: 1; place: "videos"; text: qsTr("Videos"); icon: "videos"; nudge: 2 }
        Entry { row: 2; place: "music"; text: qsTr("Music"); icon: "songs" }
        Entry { row: 3; place: "network"; text: qsTr("Network"); icon: "streaming" }
        Entry { row: 4; place: "playlists"; text: qsTr("Playlists"); icon: here ? "playlist_active" : "playlist"; marks: false }
        Entry { row: 5; place: "recent"; text: qsTr("Recent"); icon: "recent"; marks: false }
        Entry { row: 6; text: qsTr("Add item"); icon: "add"; onClicked: root.act("addFolder", null, null) }
    }

    // --- barre d'outils ---
    Item {
        id: tools
        y: -root.y; width: parent.width; height: 112 * Theme.s
        readonly property real end: root.unit - (nav.canAdd ? 100 : 64)                // bord droit de la recherche
        readonly property real fieldW: Math.max(90, Math.min(325, end - 640))
        BarButton { cx: 249; cy: 77; name: "arrow_left"; label: qsTr("Back"); enabled: nav.canBack || root.canLeave; tint: enabled ? Theme.ico : Theme.icoOff; onClicked: root.back() }
        BarButton { cx: 285; cy: 77; name: "arrow_right"; label: qsTr("Forward"); enabled: nav.canForward; tint: enabled ? Theme.ico : Theme.icoOff; onClicked: nav.forward() }
        Row {
            id: trail
            readonly property var all: nav.crumbs
            readonly property real room: Math.max(60 * Theme.s, (count.visible ? count.x : sortButton.x) - x - 20 * Theme.s)
            readonly property real whole: all.reduce((n, c) => n + fm.advanceWidth(c.name) + 22 * Theme.s, 0)
            readonly property var shown: whole > room && all.length > 2 ? [{ name: "...", place: all[all.length - 3].place }].concat(all.slice(-2)) : all
            readonly property bool tight: whole > room
            x: 307 * Theme.s; y: Math.round(76 * Theme.s - height / 2)
            FontMetrics { id: fm; font.family: "Inter"; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold }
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
                        font.weight: crumb.last && trail.shown.length > 1 ? Font.DemiBold : Font.Normal
                        width: trail.tight && text !== "..." ? Math.min(implicitWidth, (trail.room - 60 * Theme.s) / Math.min(2, trail.shown.length)) : implicitWidth
                        elide: Text.ElideRight
                        color: ca.containsMouse && !crumb.last ? Theme.icoHover : crumb.last && trail.shown.length > 1 ? Theme.heading : Theme.text
                        Tap { id: ca; anchors.fill: parent; enabled: !crumb.last; label: crumb.modelData.name; onTapped: nav.go(crumb.modelData.place) }
                    }
                    Item {
                        visible: !crumb.last
                        width: 20 * Theme.s; height: parent.height
                        Triangle { x: 8 * Theme.s; y: Math.round(parent.height / 2 - height / 2); width: 6 * Theme.s; height: 7 * Theme.s; color: Theme.textFaint }
                    }
                }
            }
        }
        PText { id: count; visible: root.unit > 1000; x: sortButton.x - 21 * Theme.s - width; y: Math.round(77 * Theme.s - height / 2); color: Theme.textDim; text: pop.countText(nav.count) }
        BarButton {
            id: sortButton
            cx: viewButton.cx - 44; cy: 77; name: "sort"; tint: Theme.textDim; label: qsTr("Sort"); onClicked: pop.sortMenu(cx - 230, 100)
            Rectangle { visible: nav.customSort; x: 22 * Theme.s; y: -Theme.s; width: 4 * Theme.s; height: width; radius: width / 2; color: Theme.accent }
        }
        BarButton { id: viewButton; cx: tools.end - tools.fieldW - 32; cy: 77; name: root.grid ? "grid" : "list"; tint: Theme.textDim; label: qsTr("View"); onClicked: pop.viewMenu(cx - 250, 100, root.grid) }
        PTextField {
            id: field
            x: (tools.end - tools.fieldW) * Theme.s; y: 60 * Theme.s; width: tools.fieldW * Theme.s; height: 34 * Theme.s
            bordered: false; fill: Theme.field; icon: "search"; placeholder: qsTr("Search"); holdEscape: true; inset: 42 * Theme.s
            onTextChanged: nav.filter = text.trim()
            onEscaped: root.clearSearch()
            onAccepted: leave()
        }
        BarButton { visible: nav.canAdd; cx: root.unit - 68; cy: 77; name: "add"; tint: Theme.textDim; label: qsTr("Add"); onClicked: pop.activate("add", "") }
        BarButton { cx: root.unit - 32; cy: 77; name: "more"; tint: Theme.textDim; label: qsTr("Folder menu"); onClicked: pop.placeMenu(nav.place, nav.title, root.unit - 280, 100) }
        Rectangle { x: 237 * Theme.s; y: 110 * Theme.s; width: root.room * Theme.s; height: Theme.border; color: Theme.panelRule }
    }

    // --- contenu : une ligne de la liste = un titre, ou une rangée de vignettes ---
    readonly property int wideCols: Math.max(1, Math.floor((room + 20) / 336))
    readonly property int squareCols: Math.max(1, Math.floor((room + 20) / 220))
    readonly property int rowCols: Math.max(1, Math.floor((room + 20) / 416))
    readonly property string plan: [grid, wideCols, squareCols, rowCols].join()
    onPlanChanged: build(true)
    property var lines: []
    // keep : même contenu, autre mise en page ; on garde le premier élément visible
    function build(keep) {
        var kinds = nav.kinds(), home = nav.place === "home", out = [], i = 0, at = -1
        if (keep && list.contentY > 60 * Theme.s) { var top = list.indexAt(0, list.contentY + 40 * Theme.s); if (top >= 0 && lines[top]) at = lines[top].at }
        function rows(from, to, shape, cols, most, sub) {
            for (var k = from, n = 0; k < to && n < most; k += cols, n++) out.push({ at: k, n: Math.min(cols, to - k), shape: shape, sub: sub })
        }
        while (i < kinds.length) {
            if (kinds[i] === "head") { out.push({ at: i, n: 0, shape: "head", sub: false }); i++; continue }
            var j = i, f = -1, video = false, audio = false
            for (; j < kinds.length && kinds[j] !== "head"; j++) {
                if (kinds[j] === "video") video = true; else if (kinds[j] === "audio") audio = true; else continue
                if (f < 0) f = j
            }
            if (!grid) rows(i, j, "row", rowCols, home ? 2 : 1e9, false)
            else {
                if (f < 0) f = j
                rows(i, f, "square", squareCols, home ? 1 : 1e9, false)                 // dossiers d'abord
                rows(f, j, video ? "wide" : "square", video ? wideCols : squareCols, home ? 1 : 1e9, audio)
            }
            i = j
        }
        lines = out
        if (at > 0) for (var l = 0; l < out.length; l++) if (out[l].at + Math.max(1, out[l].n) > at) { list.positionViewAtIndex(l, ListView.Beginning); break }
    }
    Connections {
        target: nav
        function onModelReset() { root.build(false) }
        function onPlaceChanged() { field.text = ""; list.positionViewAtBeginning() }
    }

    PText {
        visible: root.lines.length === 0
        x: 237 * Theme.s; y: 141 * Theme.s - root.y - height / 2; width: root.room * Theme.s; wrapMode: Text.WordWrap; color: Theme.textDim
        text: nav.filter !== "" ? qsTr("No results") : Library.isScanning ? qsTr("Reading your folders") : !Library.hasFolders && ["network", "playlists"].indexOf(nav.section) < 0 ? qsTr("Add a folder to see your videos and music here")
            : nav.place === "home" ? qsTr("What you play will show up here") : nav.section === "recent" ? qsTr("Nothing played yet") : qsTr("Empty")
    }
    ListView {
        id: list
        readonly property bool roams: true
        x: 230 * Theme.s; y: 112 * Theme.s - root.y                                    // 7 de marge à gauche pour le fond de la ligne survolée
        width: parent.width - x; height: parent.height - y
        clip: true; boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        cacheBuffer: 300 * Theme.s
        model: root.lines
        header: Item { height: (nav.place === "home" ? 0 : root.grid ? 19 : 24) * Theme.s; width: 1 }
        footer: Item { height: root.footRoom + 20 * Theme.s; width: 1 }
        delegate: Item {
            id: line
            required property var modelData
            required property int index
            readonly property bool head: modelData.shape === "head"
            readonly property real gap: index === 0 ? 48 : 49                          // du bas de la rangée d'avant au milieu du titre
            width: list.width
            height: (head ? gap + 32 : modelData.shape === "row" ? 42 : (modelData.shape === "wide" ? 256.75 : 279) + (modelData.sub ? 29 : 0)) * Theme.s
            Loader {
                active: line.head
                sourceComponent: Item {
                    readonly property var item: (nav.stamp, nav.at(line.modelData.at))
                    PText {
                        id: name
                        x: 7 * Theme.s; y: Math.round((line.gap - 0.5) * Theme.s - height / 2)
                        text: parent.item.name || ""
                        font.pixelSize: Theme.fontSection
                        color: ha.containsMouse ? Theme.icoHover : Theme.heading
                    }
                    SvgIcon { name: "chevron_right"; x: Math.round(name.x + name.width + 17 * Theme.s - width / 2); y: Math.round(line.gap * Theme.s - height / 2); color: ha.containsMouse ? Theme.icoHover : Theme.ico }
                    Tap { id: ha; label: name.text; y: (line.gap - 18) * Theme.s; width: name.x + name.width + 32 * Theme.s; height: 36 * Theme.s; onTapped: nav.go(parent.item.path) }
                }
            }
            Repeater {
                model: line.modelData.n
                LibTile {
                    required property int index
                    readonly property int at: line.modelData.at + index
                    item: (nav.stamp, nav.at(at))
                    shape: line.modelData.shape
                    dimmed: nav.place !== "home"
                    playing: file && item.path === root.playingPath
                    picked: pop.visible && pop.about === item.path
                    x: (7 + index * (shape === "row" ? 416 : shape === "wide" ? 336 : 220)) * Theme.s
                    width: (shape === "row" ? 416 : shape === "wide" ? 336 : 220) * Theme.s; height: line.height
                    onActivated: { field.leave(); pop.activate(item.kind, item.path) }
                    onMenuAsked: (x, y) => pop.rowMenu(item.kind, item.path, item.name, x, y)
                }
            }
        }
    }

    LibMenu {
        id: pop
        nav: nav
        onAct: (what, a, b) => root.act(what, a, b)
        onViewPicked: (grid) => Settings.set("libView", grid ? "grid" : "list")
    }
}
