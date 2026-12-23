import QtQuick
import QtQuick.Dialogs
import Pylon

// « Add Subtitles » : vers un fichier (cases à cocher) ou vers un dossier ou une playlist (chaque vidéo reliée à son fichier), depuis le PC ou une adresse.
PDialog {
    id: root
    property string file: ""
    property string folder: ""
    property int list: 0
    property string target: "folder"
    property string origin: "computer"
    property string source: ""               // dossier fouillé ; vide : à côté de chaque vidéo
    property var got: []                     // fichiers téléchargés ou choisis à la main
    property var pairs: []
    property var picks: []
    property string busy: ""
    property string trouble: ""
    signal added                             // enregistré

    title: qsTr("Add Subtitles")
    fill: Theme.panelBg
    height: Math.min(800 * Theme.s, parent ? parent.height : 10000)
    headHeight: 96 * Theme.s
    canSave: target === "file" ? touched || picks.some(p => p.on) : pairs.some(p => p.srt !== "")
    property bool touched: false

    function forFile(path, inList) { file = path; folder = path.indexOf("://") > 0 ? "" : Library.folderOf(path); list = inList || 0; start("file") }
    function forFolder(path) { file = ""; folder = path; list = 0; start("folder") }
    function start(what) { target = what; origin = "computer"; source = folder; got = []; link.text = ""; trouble = ""; busy = ""; touched = false; reload(); open() }
    function reload() {
        if (target === "file") {
            var l = origin === "computer" ? Library.subtitleChoices(file, source) : []
            for (var p of got) if (!l.some(o => o.path === p)) l.push({ path: p, name: p.replace(/.*[\\/]/, ""), on: true })
            picks = l; pairs = []
        } else {
            pairs = Library.pairSubtitles(target, target === "playlist" ? String(list) : folder, origin === "computer" ? source : "", origin === "computer" ? [] : got)
            if (origin === "link" && !got.length) pairs = pairs.map(p => Object.assign({}, p, { srt: "", srtName: "" }))
            picks = []
        }
        view.positionViewAtBeginning()
    }
    function toggle(i) { var l = picks.slice(); l[i] = Object.assign({}, l[i], { on: !l[i].on }); picks = l; touched = true }
    function give(i, path) { var l = pairs.slice(); l[i] = Object.assign({}, l[i], { srt: path, srtName: path.replace(/.*[\\/]/, "") }); pairs = l }
    onSaved: {
        if (target === "file") {
            var on = picks.filter(p => p.on).map(p => p.path)
            Library.setSubtitles(file, picks.map(p => p.path), on)
        } else Library.saveSubtitles(pairs)
        added()
    }
    Connections {
        target: Library
        function onSubtitleFetched(url, path) {
            if (url !== root.busy) return
            root.busy = ""
            if (path === "") { root.trouble = qsTr("No subtitle file at this address"); return }
            root.got = root.got.concat([path]); link.text = ""; root.touched = true; root.reload()
            if (root.target !== "file" && !root.pairs.some(p => p.srt === path)) root.trouble = qsTr("%1 matches no video here").arg(path.replace(/.*[\\/]/, ""))
        }
    }

    PDropdown {
        x: 9 * Theme.s; y: 53 * Theme.s; width: 200 * Theme.s; height: 34 * Theme.s; flat: true
        options: [root.file !== "" ? ["file", qsTr("To This File")] : null, root.folder !== "" ? ["folder", qsTr("To This Folder")] : null, root.list > 0 ? ["playlist", qsTr("To This Playlist")] : null].filter(o => o)
        value: root.target
        onPicked: (v) => { root.target = v; root.reload() }
    }
    PDropdown {
        x: 219 * Theme.s; y: 53 * Theme.s; width: 200 * Theme.s; height: 34 * Theme.s; flat: true
        options: [["computer", qsTr("From Computer")], ["link", qsTr("From Link ...")]]
        value: root.origin
        onPicked: (v) => { root.origin = v; root.trouble = ""; root.reload(); if (v === "link") link.focusInput() }
    }
    Rectangle {
        visible: root.origin === "computer"
        x: 429 * Theme.s; y: 53 * Theme.s; width: 610 * Theme.s; height: 34 * Theme.s
        radius: Theme.radiusInner; color: Theme.field
        SvgIcon { name: "folder"; x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; color: folderArea.containsMouse ? Theme.icoHover : Theme.ico }
        PText { x: 42 * Theme.s; width: parent.width - 54 * Theme.s; height: parent.height; elide: Text.ElideLeft; color: Theme.heading
                text: root.source !== "" ? Library.niceFolder(root.source) : root.list > 0 ? qsTr("Next to each video") : qsTr("Choose a folder") }
        Tap { id: folderArea; anchors.fill: parent; label: qsTr("Choose a folder"); onTapped: pickFolder.open() }
    }
    PTextField {
        id: link
        visible: root.origin === "link"
        x: 429 * Theme.s; y: 53 * Theme.s; width: 610 * Theme.s; height: 34 * Theme.s; radius: Theme.radiusInner
        bordered: false; fill: Theme.field; icon: "link"; iconColor: Theme.ico; inset: 42 * Theme.s; textColor: Theme.heading
        placeholder: qsTr("Paste a link to a subtitle file, then press Enter")
        onAccepted: { var u = text.trim(); if (u !== "") { root.trouble = ""; root.busy = u; Library.fetchSubtitle(u) } }
    }
    FolderDialog { id: pickFolder; title: qsTr("Choose a folder"); onAccepted: { root.source = Library.localPath(selectedFolder.toString()); root.got = []; root.reload() } }
    FileDialog {
        id: pickOne
        property int row: 0
        title: qsTr("Add Subtitles")
        nameFilters: [qsTr("Subtitles") + " (*.srt *.ass *.ssa *.sub *.vtt)"]
        onAccepted: root.give(row, Library.localPath(selectedFile.toString()))
    }

    // rien à montrer, téléchargement ou échec
    PText {
        visible: text !== ""
        x: 20 * Theme.s; width: 1008 * Theme.s; y: Math.round(136 * Theme.s - height / 2); horizontalAlignment: Text.AlignHCenter
        color: root.trouble !== "" ? Theme.accent : Theme.textFaint
        text: root.busy !== "" ? qsTr("Downloading…") : root.trouble !== "" && view.count === 0 ? root.trouble
            : view.count > 0 ? "" : root.target !== "file" ? qsTr("No videos here") : root.origin === "link" ? "" : qsTr("No subtitle files in this folder")
    }
    ListView {
        id: view
        readonly property bool roams: true
        visible: root.busy === ""
        y: 96 * Theme.s; width: root.width; height: root.height - y - 72 * Theme.s
        header: Item { width: 1; height: 20 * Theme.s }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.target === "file" ? root.picks : root.pairs
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool pick: modelData.path !== undefined
            readonly property bool on: pick && modelData.on
            readonly property bool linked: !pick && modelData.srt !== ""
            width: view.width; height: 40 * Theme.s
            Rectangle {
                x: 20 * Theme.s; y: 2 * Theme.s; width: 1008 * Theme.s; height: 36 * Theme.s; radius: Theme.radiusInner
                color: row.on ? Theme.track : row.pick && rowArea.containsMouse ? Theme.menuHover : "transparent"
            }
            // une vidéo seule : le fichier et sa coche
            SvgIcon { visible: row.pick; name: "subtitle"; color: Theme.textDim; x: 28 * Theme.s; anchors.verticalCenter: parent.verticalCenter }
            PText { visible: row.pick; x: 66 * Theme.s; width: 900 * Theme.s; height: parent.height; elide: Text.ElideMiddle; text: row.pick ? row.modelData.name : ""; color: Theme.heading }
            SvgIcon { visible: row.on; name: "check_active"; x: 996 * Theme.s; anchors.verticalCenter: parent.verticalCenter }
            // dossier ou playlist : la vidéo, un trait, son fichier
            SvgIcon { visible: !row.pick; name: "video"; color: Theme.textDim; x: 30 * Theme.s; y: 10 * Theme.s }
            PText { id: film; visible: !row.pick; x: 68 * Theme.s; width: Math.min(implicitWidth, 420 * Theme.s); y: Math.round(22 * Theme.s - height / 2); elide: Text.ElideMiddle; text: row.pick ? "" : row.modelData.name; color: Theme.heading }
            Row {
                visible: row.linked
                layoutDirection: Qt.RightToLeft
                x: film.x + film.width + 15 * Theme.s; y: 21 * Theme.s; width: 519 * Theme.s - x; height: 2 * Theme.s; clip: true
                spacing: 7.6 * Theme.s
                Repeater { model: row.linked ? Math.ceil(parent.width / (15.6 * Theme.s)) : 0; Rectangle { required property int index; width: 8 * Theme.s; height: 2 * Theme.s; color: Theme.linkDash } }
            }
            SvgIcon { visible: row.linked; name: "subtitle"; color: srtArea.containsMouse ? Theme.icoHover : Theme.textDim; x: 547 * Theme.s; y: 8 * Theme.s }
            PText {
                visible: !row.pick
                x: 585 * Theme.s; width: 440 * Theme.s; y: Math.round(20 * Theme.s - height / 2); elide: Text.ElideMiddle
                text: row.pick ? "" : row.linked ? row.modelData.srtName : qsTr("Choose a file")
                color: row.linked ? Theme.heading : srtArea.containsMouse ? Theme.text : Theme.textFaint
            }
            Tap { id: rowArea; enabled: row.pick; anchors.fill: parent; role: Accessible.CheckBox; label: row.pick ? row.modelData.name : ""; on: row.on; onTapped: root.toggle(row.index) }
            Tap { id: srtArea; enabled: !row.pick; x: 540 * Theme.s; width: 488 * Theme.s; height: parent.height; label: row.pick ? "" : row.modelData.name + ", " + (row.linked ? row.modelData.srtName : qsTr("Choose a file")); onTapped: { pickOne.row = row.index; pickOne.open() } }
        }
    }
    PText {
        visible: root.trouble !== "" && view.count > 0
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 20 * Theme.s; height: 32 * Theme.s
        color: Theme.accent; text: root.trouble
    }
}
