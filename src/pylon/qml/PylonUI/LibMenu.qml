import QtQuick
import QtQuick.Controls.Basic
import Pylon

// Menus et actions communs au panneau de gauche et à la bibliothèque plein écran.
// act(what, a, b) demande à la fenêtre : play (chemin, liste), queue (liste), full (lieu, en grille), addFolder, addStream, addToPlaylist (numéro),
// newPlaylist (fichier ou rien), addSubtitles (vidéo, playlist ou 0), editSubtitles (dossier), exportPlaylist (numéro, nom), message (texte).
PMenu {
    id: root
    property Browser nav: null
    property string about: ""                  // ligne ou lieu concerné
    property string aboutKind: ""
    property string aboutName: ""
    signal act(string what, var a, var b)
    signal viewPicked(bool grid)

    parent: Overlay.overlay
    modal: true; dim: false; menuWidth: 265
    onPicked: (id) => run(id)

    function countText(n) { return n === 1 ? qsTr("1 item") : qsTr("%1 items").arg(n) }
    // clic sur une ligne, une vignette ou « Add »
    function activate(kind, path) {
        if (kind === "add") {
            if (nav.section === "network") act("addStream", null, null)
            else if (nav.place === "playlists") act("newPlaylist", "", null)
            else if (nav.section === "playlists") act("addToPlaylist", Number(nav.place.slice(3)), null)
            else act("addFolder", null, null)
        } else if (kind === "video" || kind === "audio") act("play", path, nav.place === "home" ? [path] : nav.files())
        else nav.go(path)
    }

    function show(list, x, y, kind, path, name) {
        about = path; aboutKind = kind; aboutName = name
        items = list
        maxHeight = parent.height - 16 * Theme.s
        root.x = Math.max(0, Math.min(x * Theme.s, parent.width - width))
        root.y = Math.max(0, Math.min(y * Theme.s, parent.height - height - 8 * Theme.s))
        open()
    }
    function sortMenu(x, y) { show(nav.sorts().map(o => ({ id: "sort:" + o.id, text: o.text, checked: o.id === nav.sortKey })), x, y, "", "", "") }
    function viewMenu(x, y, grid) { show([{ id: "grid", text: qsTr("Grid View"), icon: "grid", checked: grid }, { id: "list", text: qsTr("List View"), icon: "list", checked: !grid }], x, y, "", "", "") }
    function placeMenu(place, name, x, y) {
        if (place.indexOf("pl:") === 0) { listMenu(place, name, x, y); return }
        var l = [{ id: "addFolder", text: qsTr("Add Folder"), icon: "new_folder_duo" }]
        if (place.indexOf("dir:") === 0) {
            l.push({ id: "editSubs", text: qsTr("Edit Subtitle Tracks"), icon: "subtitles_duo" })
            if (Library.isPinned(place.slice(4))) l.push({ id: "unpin", text: qsTr("Unpin Folder"), icon: "folder_duo" })      // épinglé avec une ancienne version
        }
        l.push({ id: "resync", text: qsTr("Resync"), icon: "refresh_duo" }, { id: "info", text: qsTr("Info"), icon: "info_duo" })
        show(l, x, y, "folder", place, name)
    }
    function listMenu(place, name, x, y) {
        var some = nav.pathsOf("playlist", place).length > 0
        show([{ id: "play", text: qsTr("Play"), icon: "playback_duo", enabled: some }, { id: "shuffle", text: qsTr("Shuffle"), icon: "shuffle_right_duo", enabled: some },
              { id: "export", text: qsTr("Export Playlist"), icon: "save_duo", enabled: some }, { id: "queue", text: qsTr("Add to Queue"), icon: "queue_duo", enabled: some },
              { id: "delete", text: qsTr("Delete Playlist"), icon: "remove" }], x, y, "playlist", place, name)
    }
    function rowMenu(kind, path, name, x, y) {
        if (kind === "playlist") listMenu(path, name, x, y)
        else if (kind === "folder") placeMenu(path, name, x, y)
        else if (kind === "video" || kind === "audio") {
            var lists = Library.playlists().map(p => ({ id: "list:" + p.id, text: p.name })), video = kind === "video"
            var known = nav.placeOf(path) !== ""
            show([{ id: "play", text: qsTr("Play"), icon: "playback_duo" }]
                .concat(video && known ? [Library.isWatched(path) ? { id: "unseen", text: qsTr("Mark as Unwatched"), icon: "check_selected_duo" } : { id: "seen", text: qsTr("Mark as Watched"), icon: "check_selected_duo" }] : [],
                        [{ id: "queue", text: qsTr("Add to Queue"), icon: "queue_duo" },
                         { id: "lists", text: qsTr("Add to Playlist"), icon: "playlist_duo", items: lists.concat(lists.length ? [{ sep: true }] : [], [{ id: "newList", text: qsTr("New") }]) },
                         { id: "reveal", text: qsTr("Show in File Explorer"), icon: "folder_duo" }],
                        known ? [{ id: "source", text: qsTr("Go to Source"), icon: "arrow_right_duo" }] : [],
                        video ? [{ id: "subs", text: qsTr("Add Subtitle Tracks"), icon: "subtitles_duo" }] : []), x, y, kind, path, name)
        }
    }
    function run(id) {
        var i = id.indexOf(":"), k = i < 0 ? id : id.slice(0, i), v = i < 0 ? "" : id.slice(i + 1), about = root.about
        var all = () => nav.pathsOf(aboutKind, about)
        switch (k) {
        case "sort": Settings.set("libSort", v); break
        case "grid": viewPicked(true); break
        case "list":
            if (v === "") { viewPicked(false); break }
            Library.addToPlaylist(Number(v), about); act("message", qsTr("Added to the playlist"), null); break
        case "addFolder": act("addFolder", null, null); break
        case "editSubs": act("editSubtitles", about.slice(4), null); break
        case "unpin": Library.togglePin(about.slice(4)); break
        case "resync": Library.rescan(); act("message", qsTr("Resyncing the library"), null); break
        case "info": act("message", aboutName + " · " + countText(about === nav.place ? nav.count : nav.pathsOf("folder", about).length), null); break
        case "play": var l = all(); act("play", l[0], l.length > 1 || aboutKind === "playlist" ? l : nav.files()); break
        case "shuffle": var m = all().map(p => [Math.random(), p]).sort((a, b) => a[0] - b[0]).map(p => p[1]); act("play", m[0], m); break
        case "queue": act("queue", all(), null); break
        case "export": act("exportPlaylist", Number(about.slice(3)), aboutName); break
        case "delete": var gone = about; Prefs.careful(qsTr("Delete this playlist? The files stay on your computer."), qsTr("Delete"), () => { if (nav.place === gone) nav.go("playlists"); Library.deletePlaylist(Number(gone.slice(3))) }); break
        case "seen": Library.markWatched(about, true); break
        case "unseen": Library.markWatched(about, false); break
        case "newList": act("newPlaylist", about, null); break
        case "reveal": Library.reveal(about); break
        case "source": nav.go(nav.placeOf(about)); break
        case "subs": act("addSubtitles", about, nav.place.indexOf("pl:") === 0 ? Number(nav.place.slice(3)) : 0); break
        }
    }
}
