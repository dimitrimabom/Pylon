import QtQuick
import Pylon

// Panneau flottant à droite du lecteur (400 de large). group : "tracks" (524 de haut), "settings" ou "lists" (946).
// Trop haut pour la fenêtre, il se réduit et son contenu défile.
Rectangle {
    id: root
    property string group: "tracks"
    property string tab: "audio"
    property real room: 10000              // hauteur disponible
    property bool open: false
    property bool showcase: false          // planche de comparaison : toutes les lignes, valeurs du design
    property bool expand: false
    property var bookmarks: []
    property int sleepChoice: 0
    property real sleepLeft: 0
    signal addSubtitles
    signal addFiles
    signal addBookmark
    signal removeBookmark(int id)
    signal advanced(string page)
    signal sleepOver
    function reloadSoon() { later.restart() }

    readonly property var groups: ({
        tracks: [{ id: "video", label: qsTr("Video"), icon: "video", active: "video_duo" }, { id: "audio", label: qsTr("Audio"), icon: "audio", active: "audio_duo" }, { id: "subs", label: qsTr("Subtitles"), icon: "subtitles", active: "subtitles_duo" }],
        settings: [{ id: "playback", label: qsTr("Playback"), icon: "playback_selected_duo", active: "playback_selected_duo" }, { id: "vset", label: qsTr("Video"), icon: "video", active: "video_duo" },
                   { id: "aset", label: qsTr("Audio"), icon: "audio", active: "audio_duo" }, { id: "sset", label: qsTr("Subtitles"), icon: "subtitles", active: "subtitles_duo" }],
        lists: [{ id: "queue", label: qsTr("Queue"), icon: "queue", active: "queue_duo" }, { id: "bookmarks", label: qsTr("Bookmarks"), icon: "bookmarks", active: "bookmarks_duo" }, { id: "chapters", label: qsTr("Chapters"), icon: "chapters", active: "chapters_duo" }]
    })
    readonly property bool foot: group === "settings" && tab !== "playback"
    function show(g, t) { group = g; tab = t; flick.contentY = 0; reload() }

    width: 400 * Theme.s
    height: Math.min(room, (group === "tracks" ? 524 : 946) * Theme.s)
    radius: Theme.radiusPanel
    color: Theme.panelBg
    Shadow { radius: parent.radius }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: (w) => w.accepted = true; onPressed: root.forceActiveFocus() }     // rien ne passe à la vidéo dessous

    property var tracks: []
    property var devices: []
    property var chapters: []
    property var queue: []
    property bool retimable: false
    function reload() {
        if (showcase) return
        if (group === "tracks") tracks = tab === "video" ? Player.videoTracks() : tab === "audio" ? Player.audioTracksNamed() : Player.subtitleTracksNamed()
        if (tab === "audio") devices = Player.outputDevices()
        if (tab === "chapters") chapters = Player.chapters()
        if (tab === "queue") queue = Player.queueItems()
        retimable = Player.canRetime()
    }
    onOpenChanged: if (open) reload()
    onTabChanged: reload()
    readonly property int rev: Player.queueRev
    onRevChanged: reloadQueue()
    function reloadQueue() { if (tab === "queue" && open && !showcase && !lists.dragging) queue = Player.queueItems() }
    readonly property string path: Player.path
    onPathChanged: if (open) later.restart()
    Timer { id: later; interval: 600; onTriggered: root.reload() }
    Timer { interval: 1500; repeat: true; running: root.open && root.group === "tracks" && !root.showcase; onTriggered: root.reload() }
    Timer {
        interval: 1000; repeat: true; running: root.sleepLeft > 0
        onTriggered: { root.sleepLeft -= 1; if (root.sleepLeft <= 0) { root.sleepLeft = 0; root.sleepChoice = 0; if (Player.playing) Player.toggle(); root.sleepOver() } }
    }

    PTabs { id: header; tabs: root.groups[root.group]; current: root.tab; onPicked: (id) => { root.tab = id; flick.contentY = 0 } }
    PanelRule { visible: root.tab === "playback"; y: 51 * Theme.s }

    ListPanel {
        id: lists
        onDraggingChanged: if (!dragging) Qt.callLater(root.reloadQueue)
        visible: root.group === "lists"
        y: 50 * Theme.s; width: parent.width; height: parent.height - y
        kind: root.group === "lists" ? root.tab : "queue"
        items: root.tab === "queue" ? root.queue : root.tab === "bookmarks" ? root.bookmarks : root.tab === "chapters" ? root.chapters : []
        repeatOn: Player.repeat && !root.showcase; shuffleOn: Player.shuffled && !root.showcase
        onPlay: (i) => Player.playIndex(i)
        onSeekTo: (t) => { if (Player.duration > 0) Player.seek(t / Player.duration) }
        onMoveItem: (a, b) => Player.moveInQueue(a, b)
        onRemoveItem: (i) => root.tab === "queue" ? Player.removeFromQueue(i) : root.removeBookmark(root.bookmarks[i][0])
        onAction: (id) => {
            if (root.tab === "bookmarks") { if (id === "add") root.addBookmark(); else if (root.bookmarks.length) root.removeBookmark(root.bookmarks[root.bookmarks.length - 1][0]) }
            else if (id === "reverse") Player.reverseQueue()
            else if (id === "repeat") Player.toggleRepeat()
            else if (id === "shuffle") Player.toggleShuffle()
            else if (id === "remove") Player.removeLast()
            else root.addFiles()
        }
    }
    Flickable {
        id: flick
        visible: root.group !== "lists"
        y: 50 * Theme.s; width: parent.width
        height: parent.height - y - (root.group === "tracks" ? 62 : root.foot ? 125 : 0) * Theme.s
        contentHeight: body.item ? body.item.height : 0
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Loader {
            id: body
            sourceComponent: root.group === "tracks" ? tracksTab : root.group === "settings" ? ({ playback: playbackTab, vset: videoTab, aset: audioTab, sset: subsTab })[root.tab] : null
        }
        Rectangle {        // repère de défilement
            visible: flick.contentHeight > flick.height + 1
            parent: root; x: 394 * Theme.s; width: 3 * Theme.s; radius: width / 2; color: Theme.textFaint
            opacity: flick.moving ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 200 } }
            y: flick.y + flick.contentY / Math.max(1, flick.contentHeight) * flick.height; height: flick.height * flick.height / Math.max(1, flick.contentHeight)
        }
    }
    Component { id: tracksTab; TracksPanel { kind: root.tab; tracks: root.tracks; devices: root.devices
        onPicked: (id) => { if (root.tab === "video") Player.setVideoTrack(id); else if (root.tab === "audio") Player.setAudioTrack(id); else Player.setSubtitleTrack(id); root.reload() }
        onDevicePicked: (id) => { Settings.set("audioDevice", id); Player.setOutputDevice(id); root.reload() }
        onRefresh: root.reload(); onEdit: root.show("settings", "sset"); onAdd: root.addSubtitles() } }
    Component { id: playbackTab; PlaybackPanel { showcase: root.showcase; sleepChoice: root.sleepChoice; sleepLeft: root.sleepLeft; onSleepPicked: (m) => { root.sleepChoice = m; root.sleepLeft = m * 60 } } }
    Component { id: videoTab; VideoPanel { showcase: root.showcase; expand: root.expand } }
    Component { id: audioTab; AudioPanel { showcase: root.showcase; expand: root.expand } }
    Component { id: subsTab; SubtitlePanel { showcase: root.showcase; retimable: root.retimable } }

    PButton {
        visible: root.group === "tracks"
        x: 20 * Theme.s; y: parent.height - 52 * Theme.s; width: 360 * Theme.s; kind: "wide"; fill: Theme.track; text: qsTr("Show Preferences"); textColor: Theme.textDim
        onClicked: root.show("settings", { video: "vset", audio: "aset", subs: "sset" }[root.tab])
    }
    // pied toujours visible : préréglage et réglages complets
    Rectangle {
        id: footer
        visible: root.foot
        y: parent.height - height; width: parent.width; height: 125 * Theme.s
        bottomLeftRadius: Theme.radiusPanel; bottomRightRadius: Theme.radiusPanel; color: Theme.panelFootBg
        Rectangle { width: parent.width; height: Theme.s; color: Theme.controlHover }
        Rectangle {
            id: preset
            x: 20 * Theme.s; y: 21 * Theme.s; width: 360 * Theme.s; height: 42 * Theme.s; radius: Theme.radiusInner; color: Theme.track
            PText { x: 16 * Theme.s; width: 300 * Theme.s; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: root.showcase || Settings.data.preset === "Default Preset" ? qsTr("Default Preset") : Settings.data.preset }
            SvgIcon { name: "chevron_up"; anchors.right: parent.right; anchors.rightMargin: 16 * Theme.s; anchors.verticalCenter: parent.verticalCenter }
            Tap { anchors.fill: parent; role: Accessible.ComboBox; label: qsTr("Preset") + ", " + (Settings.data.preset === "Default Preset" ? qsTr("Default Preset") : Settings.data.preset); onTapped: root.openPresets() }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: 80 * Theme.s; spacing: 6 * Theme.s
            SvgIcon { size: 20 * Theme.s; name: "settings"; color: adv.containsMouse ? Theme.text : Theme.textDim; anchors.verticalCenter: parent.verticalCenter }
            PText { text: qsTr("Open Advanced Settings"); color: adv.containsMouse ? Theme.text : Theme.textDim }
        }
        Tap { id: adv; label: qsTr("Open Advanced Settings"); x: 90 * Theme.s; y: 72 * Theme.s; width: 220 * Theme.s; height: 38 * Theme.s
                    onTapped: root.advanced({ vset: "video", aset: "audio", sset: "subtitles" }[root.tab]) }
    }
    function openPresets() {
        presetMenu.items = [{ id: "new", text: qsTr("New Preset"), icon: "add", dim: true }].concat(
            Fx.presetNames.map(n => ({ id: "use:" + n, text: n, icon: "more", checked: Settings.data.preset === n,
                                       iconItems: [{ id: "save:" + n, text: qsTr("Save current settings"), icon: "save_duo" }, { id: "del:" + n, text: qsTr("Delete"), icon: "remove" }] })),
            [{ id: "use:Default Preset", text: qsTr("Default Preset"), checked: Settings.data.preset === "Default Preset" }])
        presetMenu.open()
    }
    PMenu {
        id: presetMenu
        width: 364 * Theme.s; x: 18 * Theme.s; y: footer.y + 21 * Theme.s - 35 * Theme.s - height
        rowHeight: 40 * Theme.s; edge: Theme.s; fill: Theme.control; corner: Theme.radius
        maxHeight: footer.y - 60 * Theme.s
        closePolicy: PMenu.CloseOnPressOutside | PMenu.CloseOnEscape
        onPicked: (id) => {
            var i = id.indexOf(":"), k = i < 0 ? id : id.slice(0, i), n = id.slice(i + 1)
            if (k === "new") Fx.newPreset(); else if (k === "use") Fx.apply(n); else if (k === "save") Fx.savePreset(n); else if (k === "del") Fx.removePreset(n)
        }
    }
}
