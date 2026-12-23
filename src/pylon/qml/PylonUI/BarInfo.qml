import QtQuick

// Ce que montrent les barres, ce qu'on y fait, et leur disposition : trois listes d'éléments (`top`, `upper`, `lower`).
// `upper` est la rangée du dessus, vide tant qu'on n'y met rien. Un élément n'y est qu'une fois, sauf l'espace et le trait.
QtObject {
    id: root

    // --- état ---
    property bool playing: false
    property real position: 0
    property real volume: 0.35
    property real durationSec: 0
    property string timeText: ""              // planches de comparaison seulement
    property var marks: []
    property var wave: []
    property bool music: false
    property bool syncOn: false
    property var syncCues: []
    property real syncDelay: 0
    property var activeItems: []              // boutons allumés
    property bool sidebarOpen: false
    property string title: "Pylon"
    property string fileName: ""
    property string artist: ""
    property string folderName: "Videos"
    property string thumb: ""

    // --- demandes ---
    signal acted(string id)                   // un bouton, par son nom
    signal seekMoved(real v)
    signal seekHovered(real sec, real x)      // x dans la fenêtre
    signal volumeMoved(real v)
    signal delayStep(int ms)
    signal cueJump(int dir)

    function fmt(t) {
        t = Math.max(0, Math.floor(t))
        function two(n) { return (n < 10 ? "0" : "") + n }
        return two(Math.floor(t / 3600)) + ":" + two(Math.floor(t % 3600 / 60)) + ":" + two(t % 60)
    }
    function textOf(id) {
        return ({ title: title, fileName: fileName, artist: artist, folderText: folderName })[id] || ""
    }

    // --- éléments : [icône, nom] ---
    readonly property var defs: ({
        spacer: ["", qsTr("Spacer")], divider: ["", qsTr("Divider")],
        speed: ["speed", qsTr("Playback Speed")], forward10: ["forward_10_sec", qsTr("Forward 10s")], backward10: ["backward_10_sec", qsTr("Backward 10s")],
        forward15: ["forward_15_sec", qsTr("Forward 15s")], backward15: ["backward_15_sec", qsTr("Backward 15s")], stop: ["stop", qsTr("Stop")],
        repeat: ["repeat_right", qsTr("Repeat")], shuffle: ["shuffle_right", qsTr("Shuffle")], record: ["record", qsTr("Record")], snapshot: ["snapshot", qsTr("Snapshot")],
        pip: ["pip", qsTr("Picture in Picture")], hdr: ["hdr", qsTr("HDR")], zoom: ["zoom", qsTr("Zoom")], rightbar: ["sidebar_right", qsTr("Right Sidebar")],
        quit: ["quit", qsTr("Quit Pylon")], prefs: ["settings", qsTr("Pylon Settings")], home: ["home", qsTr("Go Home")], thumbnail: ["", qsTr("Thumbnail")],
        fileName: ["info", qsTr("File Name")], artist: ["info", qsTr("Artist Name")], folderText: ["info", qsTr("Folder Name")], playlistText: ["info", qsTr("Playlist Name")],
        properties: ["info", qsTr("Properties")], replay: ["replay", qsTr("Replay")], chapters: ["chapters", qsTr("Chapters")], favorite: ["favorite", qsTr("Favorite")],
        bookmark: ["bookmark", qsTr("Bookmark")], bookmarks: ["bookmarks", qsTr("Bookmarks")], playlists: ["playlist", qsTr("Playlists")],
        // éléments déjà placés dans la disposition de départ
        menu: ["more", qsTr("Menu")], sidebar: ["sidebar_left", qsTr("Library")], folder: ["folder", qsTr("Folder")], title: ["info", qsTr("Title")],
        minimize: ["minimize", qsTr("Minimize")], maximize: ["maximize", qsTr("Maximize")], fullscreen: ["fullscreen", qsTr("Fullscreen")], close: ["close", qsTr("Close")],
        prev: ["previous", qsTr("Previous")], play: ["play", qsTr("Play")], next: ["next", qsTr("Next")], seek: ["", qsTr("Seek Bar")], volume: ["volume_high", qsTr("Volume")],
        audio: ["audio", qsTr("Audio Tracks")], subs: ["subtitles", qsTr("Subtitles")], settings: ["playback_settings", qsTr("Playback Settings")], queue: ["lists", qsTr("Queue")]
    })
    readonly property var small: ["forward15", "backward15", "quit", "prefs", "home", "thumbnail", "fileName", "artist", "folderText", "playlistText", "properties", "replay", "chapters", "favorite", "bookmarks"]
    // ordre du design ; ce que Pylon ne sait pas faire (`missing`) n'est montré que sur la planche de comparaison
    readonly property var catalog: ["spacer", "divider", "speed", "forward10", "backward10", "forward15", "backward15", "stop", "repeat",
        "shuffle", "record", "snapshot", "pip", "hdr", "zoom", "rightbar", "quit", "prefs",
        "home", "thumbnail", "fileName", "artist", "folderText", "playlistText", "properties", "replay", "chapters", "favorite", "bookmark", "bookmarks", "playlists"]
    readonly property var missing: ["record", "hdr", "playlistText", "properties"]
    function isGap(id) { return id === "spacer" || id === "divider" }

    // --- dispositions ---
    readonly property var standard: ({
        top: ["menu", "sidebar", "divider", "folder", "spacer", "title", "spacer", "minimize", "maximize", "fullscreen", "close"],
        upper: [],
        lower: ["prev", "play", "next", "seek", "volume", "audio", "subs", "settings", "queue"] })
    property var layout: standard
    property var draft: null                  // disposition en cours de modification
    readonly property bool editing: draft !== null
    readonly property var shown: draft || layout

    function copy(l) { return { top: l.top.slice(), upper: l.upper.slice(), lower: l.lower.slice() } }
    function same(a, b) { return JSON.stringify(copy(a)) === JSON.stringify(copy(b)) }
    // réglage enregistré : une disposition complète, ou l'ancienne liste des boutons de droite
    function read(saved, bar) {
        if (saved && saved.top && saved.lower) {
            var l = {}
            for (var r of ["top", "upper", "lower"]) l[r] = (saved[r] || []).filter(id => defs[id] !== undefined)
            return l
        }
        var d = copy(standard)
        if (bar && bar.length) d.lower = d.lower.slice(0, 5).concat(bar.filter(id => defs[id] !== undefined))
        return d
    }
    // éléments qu'on peut encore ajouter
    function palette(l, all) {
        var used = l.top.concat(l.upper, l.lower)
        var out = catalog.filter(id => isGap(id) || (used.indexOf(id) < 0 && (all || missing.indexOf(id) < 0)))
        return all ? out : out.concat(standard.top.concat(standard.lower).filter(id => !isGap(id) && used.indexOf(id) < 0))
    }
    function accepts(row, id) { return row !== "top" || (id !== "seek" && id !== "spacer") }
    // enlève l'élément `i` d'une rangée ; la barre de lecture laisse un espace, pour que rien ne se déplace à droite
    function without(l, row, i) {
        var d = copy(l), id = d[row][i]
        d[row].splice(i, 1)
        if (id === "seek" && d[row].length > 0 && d[row].indexOf("spacer") < 0) d[row].splice(i, 0, "spacer")
        return d
    }
    function withItem(l, row, i, id) {
        var d = copy(l)
        d[row].splice(i, 0, id)
        if (id === "seek") {                  // elle prend la place de l'espace voisin
            if (d[row][i + 1] === "spacer") d[row].splice(i + 1, 1)
            else if (d[row][i - 1] === "spacer") d[row].splice(i - 1, 1)
        }
        return d
    }
    // dépose `id` dans `row` avant l'élément `i` ; `from` = { row, index } s'il était déjà dans une barre
    function moved(l, id, from, row, i) {
        if (!accepts(row, id)) return l
        if (!from) return withItem(l, row, i, id)
        if (from.row === row) {
            var d = copy(l)
            if (i === from.index || i === from.index + 1) return l
            d[row].splice(from.index, 1); d[row].splice(i > from.index ? i - 1 : i, 0, id)
            return d
        }
        return withItem(without(l, from.row, from.index), row, i, id)
    }
    // à enregistrer : une rangée du bas vide laisse sa place à celle du dessus
    function tidy(l) {
        var d = copy(l)
        if (d.lower.length === 0) { d.lower = d.upper; d.upper = [] }
        return d
    }
}
