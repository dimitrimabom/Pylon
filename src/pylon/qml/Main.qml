import QtQuick
import QtQuick.Window
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import Pylon
import PylonUI

Window {
    id: win
    // la fenêtre du design, sans dépasser 85 % de l'écran ; --size impose une taille exacte à l'échelle 1
    width: forceWidth || Math.round(Math.min(1920 * Theme.s, Screen.desktopAvailableWidth * 0.85))
    height: forceHeight || Math.round(Math.min(1080 * Theme.s, Screen.desktopAvailableHeight * 0.85))
    minimumWidth: 720
    minimumHeight: 420
    visible: true
    color: Theme.windowBg
    title: inPlayer && Player.hasMedia && Settings.data.titleFile ? Player.title : "Pylon"
    flags: Qt.Window | Qt.FramelessWindowHint

    // écran courant : « library » (parcourir) ou « player » (regarder)
    property string screen: startInPlayer ? "player" : "library"
    readonly property bool inPlayer: screen === "player"
    function playMedia(path, paths) {
        Library.played(path)
        resumeAt = Library.savedPosition(path)
        if (Settings.data.resumeMode !== "ask" || !Settings.data.remember) { if (Settings.data.resumeMode === "never" || !Settings.data.remember) resumeAt = 0 }
        if (resumeAt > 0 && Settings.data.resumeMode === "ask") resumeTimer.restart()
        var low = String(path).toLowerCase()
        if (/\.m3u8?$/.test(low) && (low.indexOf("://") < 0 || low.startsWith("file:"))) {      // une adresse .m3u8 est un direct : libVLC la lit
            if (Player.loadM3u(path) > 0) { screen = "player"; poke() } return }
        if (paths && paths.length > 0 && paths.indexOf(path) >= 0) Player.playQueue(paths, paths.indexOf(path))
        else Player.open(path)
        if (Settings.data.speed !== 1.0) Player.setRate(Settings.data.speed)
        Player.setAspect(Settings.data.aspect)
        if (resumeAt > 0 && Settings.data.resumeMode === "always") autoResume.restart()
        if (!Settings.data.autoplay) autoPause.restart()
        opening = true
        if (Settings.data.compact) uiHidden = true
        screen = "player"
        poke()
    }
    function showLibrary() {
        if (Player.hasMedia && Settings.data.remember) Library.saveProgress(Player.path, Player.position * Player.duration, Player.duration)
        uiShown = true
        screen = "library"
    }

    // --- fenêtre : place retenue, au-dessus des autres, taille et plein écran à l'ouverture d'une vidéo (réglages Interface et Video) ---
    property bool opening: false           // un fichier vient d'être ouvert, sa taille n'est pas encore connue
    readonly property bool placed: visibility === Window.Windowed && !pip && !forceWidth && shotPath === ""
    function keepPlace() { if (placed && Settings.data.rememberWindow) placeTimer.restart() }
    onXChanged: keepPlace()
    onYChanged: keepPlace()
    Timer { id: placeTimer; interval: 800; onTriggered: if (win.placed) Settings.set("window", [win.x, win.y, win.width, win.height]) }
    function restorePlace() {
        var g = Settings.data.window || []
        if (forceWidth || shotPath !== "" || !Settings.data.rememberWindow || g.length !== 4) return
        // seulement si la barre de titre reste attrapable sur un des écrans d'aujourd'hui
        if (!Qt.application.screens.some(s => g[0] + g[2] > s.virtualX + 100 && g[0] < s.virtualX + s.width - 100 && g[1] >= s.virtualY - 5 && g[1] < s.virtualY + s.height - 100)) return
        win.width = Math.max(minimumWidth, g[2]); win.height = Math.max(minimumHeight, g[3]); win.x = g[0]; win.y = g[1]
    }
    readonly property bool onTop: Settings.data.onTop === true
    onOnTopChanged: raiseFlag()
    function raiseFlag() { win.flags = onTop || pip ? win.flags | Qt.WindowStaysOnTopHint : win.flags & ~Qt.WindowStaysOnTopHint }
    function toggleFull() {
        if (visibility === Window.FullScreen) { showNormal(); return }
        var s = Qt.application.screens[Settings.data.fsScreen]
        if (s && s !== win.screen && s.name !== win.screen.name) { win.x = s.virtualX + 40; win.y = s.virtualY + 40 }
        showFullScreen()
    }
    function fitVideo(w, h) {
        if (visibility !== Window.Windowed || pip) return
        var bw = 20 * Theme.s, bh = 95 * Theme.s, dpr = Screen.devicePixelRatio
        var k = Math.min(1, (Screen.desktopAvailableWidth * 0.95 - bw) / (w / dpr), (Screen.desktopAvailableHeight * 0.95 - bh) / (h / dpr))
        var nw = Math.max(minimumWidth, Math.round(w / dpr * k + bw)), nh = Math.max(minimumHeight, Math.round(h / dpr * k + bh))
        win.x = Math.max(Screen.virtualX, win.x + (win.width - nw) / 2); win.y = Math.max(Screen.virtualY, win.y + (win.height - nh) / 2)
        win.width = nw; win.height = nh
    }
    Timer {
        running: win.opening; repeat: true; interval: 100
        property int turns: 0
        onRunningChanged: turns = 0
        onTriggered: {
            var v = Player.videoSize()
            if (v.length === 2) {
                win.opening = false
                if (Settings.data.fitWindow === "open") win.fitVideo(v[0], v[1])
                if (Settings.data.startFull && !win.music && !win.fullscreen) win.toggleFull()
            } else if (++turns > 50) win.opening = false        // musique, ou fichier illisible
        }
    }
    Binding { target: win; property: "awake"; value: Settings.data.keepAwake && Player.playing && !win.music }
    property bool awake: false
    onAwakeChanged: System.keepAwake(awake)

    // --- panneau de gauche : la bibliothèque à côté de la vidéo, qui se rétrécit ---
    property bool leftOpen: false
    property bool leftSeen: false          // déjà ouvert une fois : il revient où on l'avait laissé
    readonly property bool leftShown: leftOpen && inPlayer && !edgeMode && !pip
    function openLeft(place) {
        if (fullscreen) win.showNormal()
        uiHidden = false
        if (place || !leftSeen) leftPanel.open(place || leftPanel.browser.placeOf(Player.path) || "home")
        leftSeen = leftOpen = true
        poke()
    }
    function toggleLeft() { if (leftShown) { leftPanel.closeSearch(); leftOpen = false } else openLeft("") }
    // même lieu, dans la bibliothèque plein écran
    function openFull(place, asGrid) {
        if (asGrid) Settings.set("libView", "grid")
        if (place !== "") library.open(place)
        showLibrary()
    }
    // demandes du panneau de gauche et de la bibliothèque (voir LibMenu)
    function libAct(what, a, b) {
        switch (what) {
        case "play": playMedia(a, b); break
        case "queue": Player.addToQueue(a); osd(a.length === 1 ? qsTr("Added to the queue") : qsTr("%1 items added to the queue").arg(a.length)); break
        case "full": openFull(a, b); break
        case "addFolder": folderDialog.open(); break
        case "addStream": openDialog(); break
        case "newPlaylist": playlistDialog.start(a ? [a] : []); break
        case "addToPlaylist": listFiles.list = a; listFiles.open(); break
        case "addSubtitles": subsDialog.forFile(a, b || 0); break
        case "editSubtitles": subsDialog.forFolder(a); break
        case "exportPlaylist": exportDialog.list = a; exportDialog.currentFile = exportDialog.currentFolder + "/" + b.replace(/[\\/:*?"<>|]/g, "_") + ".m3u8"; exportDialog.open(); break
        case "message": osd(a); break
        }
    }
    // lignes lâchées hors du panneau : sur la file, elles s'ajoutent ; sur la vidéo, elles se lisent
    function dropMedia(x, y, paths) {
        var p = sidePanel.mapFromItem(null, x, y)
        if (sidePanel.visible && sidePanel.contains(p)) { if (sidePanel.tab === "queue") Player.addToQueue(paths) }
        else if (x > stage.x && y > stage.y && y < stage.y + stage.height) playMedia(paths[0], paths)
    }
    Timer { running: startLeft !== ""; interval: 200; onTriggered: win.openLeft(startLeft) }

    // interface masquée : plein écran + lecture + souris immobile
    property bool uiShown: true
    readonly property bool fullscreen: win.visibility === Window.FullScreen && !forceWidth   // --size 1920x1080 couvre l'écran sans être un plein écran
    // position affichée : garde la valeur demandée un instant, le temps que libVLC la rattrape
    property real held: -1

    function fmt(sec) {
        var s = Math.floor(sec)
        var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60
        function two(n) { return (n < 10 ? "0" : "") + n }
        return two(h) + ":" + two(m) + ":" + two(r)
    }
    function poke() {
        uiShown = true
        hideTimer.restart()
    }
    // plein écran : les barres n'apparaissent que près des bords haut et bas, et disparaissent dès qu'on s'en éloigne
    // (même règle quand l'interface est masquée avec Ctrl+\)
    property bool uiHidden: false
    readonly property bool edgeMode: inPlayer && (fullscreen || uiHidden)
    readonly property real frame: fullscreen ? 0 : 10 * Theme.s       // bord autour de la vidéo
    readonly property bool uiBusy: mainMenu.visible || panelOpen || held >= 0 || uiPinned || keyOnBars || keyReveal
    // curseur : visible dès que la souris bouge, caché après 1,5 s d'immobilité en plein écran
    property bool curHidden: false
    Timer { id: cursorTimer; interval: 1500; onTriggered: win.curHidden = true }
    function pointer(y) {
        curHidden = false; cursorTimer.restart()
        if (!edgeMode) { poke(); return }
        if (fullscreen && !Settings.data.fsControls && !uiPinned) return
        var t = y < 60 * Theme.s, b = y > height - controlBar.height - 26 * Theme.s
        if (t || b || uiBusy) {
            uiTop = uiBottom = uiShown = true;      // les deux barres ensemble
             edgeTimer.stop()
        } else edgeTimer.restart()
    }
    // test : simule le plein écran avec la souris au milieu, puis près du bas
    Timer { running: openMenu === "edge"; interval: 800; onTriggered: { win.showFullScreen(); edgeStep.start() } }
    Timer { running: openMenu === "open"; interval: 1500; onTriggered: win.openDialog() }
    Timer { id: edgeStep; interval: 1200; onTriggered: win.pointer(win.height - 20) }
    // plein écran : on lit la vraie position de la souris toutes les 120 ms ; hors des bords haut/bas (ou hors fenêtre), les barres se cachent
    Timer {
        running: win.edgeMode; repeat: true; interval: 120
        onTriggered: {
            var p = PointerInfo.pos(), y = p[1] - win.y, x = p[0] - win.x
            var inside = x >= 0 && x < win.width && y >= 0 && y < win.height
            if (inside && (Settings.data.fsControls || !win.fullscreen || win.uiPinned) && (y < 60 * Theme.s || y > win.height - controlBar.height - 26 * Theme.s)) win.pointer(y)
            else if (!win.uiBusy) { edgeTimer.stop(); win.uiShown = false; win.uiTop = false; win.uiBottom = false }
        }
    }
    property bool uiPinned: false          // touche I : les barres restent affichées en plein écran
    property bool uiTop: false
    property bool uiBottom: false
    Timer { id: edgeTimer; interval: 250; onTriggered: if (win.edgeMode && !win.uiBusy) { win.uiShown = false; win.uiTop = false; win.uiBottom = false } }

    // picture-in-picture : petite fenêtre toujours au-dessus des autres
    property bool pip: false
    property rect pipBack: Qt.rect(0, 0, 0, 0)
    function togglePip() {
        if (!pip) {
            pipBack = Qt.rect(win.x, win.y, win.width, win.height)
            if (win.visibility !== Window.Windowed) win.showNormal()
            pip = true
            raiseFlag()
            win.width = 480; win.height = 300
            win.x = Screen.desktopAvailableWidth - 500; win.y = Screen.desktopAvailableHeight - 340
        } else {
            win.x = pipBack.x; win.y = pipBack.y; win.width = pipBack.width; win.height = pipBack.height
            pip = false
            raiseFlag()
        }
    }
    function seekTo(v) {
        held = v
        holdTimer.restart()
        Player.seek(v)
    }
    // signets et bouton « Continue ? »
    property var marks: []
    property var barCues: []
    readonly property string barPath: Player.path
    function reloadCues() { barCues = Player.subtitleCues() }
    onBarPathChanged: reloadCues()
    readonly property string cueState: Player.subtitleSpeed + "/" + Player.subtitleFactor
    onCueStateChanged: reloadCues()
    function jumpCue(dir) {
        var now = Player.position * Player.duration, d = Player.subtitleDelay / 1000, best = -1
        for (var i = 0; i < barCues.length; i++) {
            var a = barCues[i][0] + d
            if (dir > 0 && a > now + 0.3) { best = a; break }
            if (dir < 0 && a < now - 1.0) best = a
        }
        if (best >= 0 && Player.duration > 0) Player.seek(best / Player.duration)
    }
    property real resumeAt: 0
    function fmtTime(t) { t = Math.floor(t); var h = Math.floor(t / 3600), m = Math.floor(t % 3600 / 60), s = t % 60; return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (s < 10 ? "0" : "") + s }
    function reloadMarks() { marks = Library.bookmarks(Player.path) }
    function addBookmark() { if (!Player.hasMedia) return; Library.addBookmark(Player.path, Player.position * Player.duration); reloadMarks(); osd(qsTr("Bookmark %1").arg(fmtTime(Player.position * Player.duration))) }
    function removeBookmark(id) { Library.removeBookmark(id); reloadMarks() }
    readonly property string curPath: Player.path
    onCurPathChanged: { reloadMarks(); loadWave(); loadArt(); hoverSec = -1; hoverImage = "" }
    Timer { id: autoResume; interval: 700; onTriggered: { if (win.resumeAt > 0 && Player.duration > 0) Player.seek(win.resumeAt / Player.duration); win.resumeAt = 0 } }
    Timer { id: autoPause; interval: 500; onTriggered: if (Player.playing) Player.toggle() }
    Connections { target: Settings; function onChanged() { Player.setAspect(Settings.data.aspect) } }
    Timer { id: resumeTimer; interval: 9000; onTriggered: win.resumeAt = 0 }
    // panneau de droite : il flotte sur la vidéo, sans la réduire
    property bool panelOpen: false
    property real panelT: panelOpen ? 1 : 0
    Behavior on panelT { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    readonly property string panelIcon: !panelOpen ? "" : sidePanel.group === "settings" ? "settings" : sidePanel.group === "lists" ? "queue" : sidePanel.tab === "video" ? "" : sidePanel.tab
    function openPanel(tab) {
        for (var g in sidePanel.groups) if (sidePanel.groups[g].some(t => t.id === tab)) sidePanel.show(g, tab)
        panelOpen = true
        hideTimer.restart()
    }
    function togglePanel(icon) { if (panelOpen && panelIcon === icon) panelOpen = false; else openPanel({ settings: "playback", queue: "queue", audio: "audio", subs: "subs", speed: "playback" }[icon]) }
    onInPlayerChanged: if (!inPlayer) panelOpen = false
    Timer { running: startPanel !== "" || ["audio", "subs", "speed"].indexOf(openMenu) >= 0; interval: 300; onTriggered: win.openPanel(startPanel || (openMenu === "speed" ? "playback" : openMenu)) }
    // la géométrie de la scène ne s'anime que lors d'un affichage/masquage des barres (pas pendant un redimensionnement)
    property bool animGeom: false
    Timer { id: animGeomTimer; interval: 260; onTriggered: win.animGeom = false }
    onUiShownChanged: { animGeom = true; animGeomTimer.restart() }
    function openFile() { fileDialog.open() }
    function openDialog() { openDlg.open() }

    // réglages -> thème
    readonly property bool sysDark: Qt.styleHints.colorScheme !== Qt.Light
    Binding { target: Theme; property: "accent"; value: forceAccent || Settings.data.accent }
    Binding { target: Theme; property: "userScale"; value: forceWidth ? 1 : Number(Settings.data.uiScale || 0) }
    Binding { target: Theme; property: "autoScale"; value: Math.max(0.75, Math.min(1.5, Screen.width / 1920)) }
    Binding { target: Theme; property: "light"
              value: Settings.data.theme === "light" || (Settings.data.theme === "system" && !win.sysDark) }
    property bool showOnboarding: forceOnboarding >= 0 || (!Settings.data.onboarded && !startInPlayer && startSection === "" && shotPath === "")


    Timer {
        id: hideTimer
        interval: Settings.data.hideAfter * 1000
        onTriggered: if (!win.edgeMode && !win.keyOnBars && !bars.editing && win.inPlayer && (win.fullscreen || Settings.data.autohide === "always") && Settings.data.autohide !== "never" && Player.playing && !mainMenu.visible && !contextMenu.visible && !win.panelOpen && !win.leftOpen) win.uiShown = false
    }
    Timer { id: holdTimer; interval: 600; onTriggered: win.held = -1 }
    onEdgeModeChanged: { uiPinned = false; if (edgeMode) { uiShown = false; uiTop = false; uiBottom = false } else poke() }

    // posé sur la fenêtre elle-même : dans un élément au-dessus des autres, il bloquerait tous leurs effets de survol
    HoverHandler {
        onPointChanged: win.pointer(point.position.y)
        onHoveredChanged: if (!hovered && win.edgeMode) edgeTimer.restart()
    }

    Rectangle { anchors.fill: parent; color: Theme.windowBg }      // fond visible aussi dans les captures
    // ce que montrent les barres, et leur disposition
    BarInfo {
        id: bars
        layout: read(Settings.data.layout, Settings.data.bar)
        playing: Player.playing
        position: win.held >= 0 ? win.held : Player.position
        volume: Math.min(1, Player.volume / win.topVolume)
        durationSec: Player.duration
        marks: win.marks
        wave: win.wave
        music: win.music
        syncOn: Settings.data.subBar === true && Player.path !== ""
        syncCues: win.barCues
        syncDelay: Player.subtitleDelay / 1000
        sidebarOpen: win.leftShown
        title: !Player.hasMedia || !Settings.data.titleFile ? "Pylon" : win.trackTitle
        fileName: Player.path.replace(/\\/g, "/").split("/").pop()
        artist: win.trackArtist
        folderName: { var f = Player.path.replace(/\\/g, "/").split("/"); return f.length > 1 && f[f.length - 2] !== "" ? f[f.length - 2] : "Videos" }
        thumb: win.art.cover || (Player.path !== "" && win.libRev >= 0 ? Library.about(Player.path).thumb : "")
        activeItems: [win.panelIcon, win.panelOpen ? "rightbar" : "", win.panelOpen ? ({ video: "zoom", bookmarks: "bookmarks", chapters: "chapters" })[sidePanel.tab] || "" : "", win.pip ? "pip" : "", win.fullscreen ? "fullscreen" : "",
                      mainMenu.visible ? "menu" : "", Player.shuffled ? "shuffle" : "", Player.repeat ? "repeat" : "", win.favorite ? "favorite" : ""]
        onActed: (id) => win.barAction(id)
        onSeekMoved: (v) => win.seekTo(v)
        onSeekHovered: (sec, x) => win.hoverSeek(sec, x)
        onVolumeMoved: (v) => { Player.setVolume(v * win.topVolume); win.osd(qsTr("Volume %1 %").arg(Math.round(v * win.topVolume * 100)), v) }
        onDelayStep: (ms) => { Player.setSubtitleDelayMs(Player.subtitleDelay + ms); win.osd(qsTr("Subtitle delay %1 s").arg((Player.subtitleDelay / 1000).toFixed(1))) }
        onCueJump: (d) => win.jumpCue(d)
    }
    property int libRev: 0
    readonly property bool favorite: libRev >= 0 && Player.path !== "" && Library.isFavorite(Player.path)
    Connections { target: Library; function onChanged() { win.libRev++ } }
    TitleBar {
        id: titleBar
        z: 10
        width: parent.width
        win: win
        info: bars
        editor: customizer
        library: !win.inPlayer
        opacity: (win.edgeMode ? win.uiTop : win.uiShown) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        visible: opacity > 0
        onCustomize: win.openPage("customize")
    }

    LibraryView {
        id: library
        visible: !win.inPlayer
        y: 40 * Theme.s; width: parent.width; height: parent.height - y
        playingPath: Player.path
        canLeave: Player.hasMedia
        footRoom: mini.visible ? win.height - mini.y : 0
        onAct: (what, a, b) => win.libAct(what, a, b)
        onLeave: win.screen = "player"
        Component.onCompleted: if (startSection !== "") { open(startSection === "home" ? "videos" : "home"); open(startSection) }
    }

    FolderDialog {
        id: folderDialog
        title: qsTr("Add a folder to the library")
        onAccepted: Library.addFolder(selectedFolder.toString())
    }

    // mémorise où l'on en est (pour « Continue Watching » et les barres sous les vignettes)
    Timer {
        interval: 3000
        running: Player.hasMedia && Player.playing
        repeat: true
        onTriggered: if (Settings.data.remember) Library.saveProgress(Player.path, Player.position * Player.duration, Player.duration)
    }

    // zone vidéo
    Rectangle {
        id: stage
        visible: win.inPlayer
        readonly property real topEdge: win.edgeMode ? win.frame : (win.uiShown ? titleBar.height : win.frame)
        x: win.leftShown ? leftPanel.width : win.frame
        y: topEdge
        width: parent.width - x - win.frame
        height: parent.height - y - (win.uiShown && !win.edgeMode ? controlBar.height : win.frame)
        radius: win.fullscreen ? 0 : Theme.radiusPanel
        topLeftRadius: win.leftShown ? 0 : radius; bottomLeftRadius: topLeftRadius
        color: Theme.stageBg
        clip: true
        Behavior on y { enabled: win.animGeom; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: win.animGeom; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        Rectangle {
            visible: !Player.hasMedia
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: parent.height * 0.244
            bottomLeftRadius: stage.bottomLeftRadius; bottomRightRadius: stage.radius
            color: Theme.ground
        }
        Icon {
            visible: !Player.hasMedia
            anchors.centerIn: parent
            vw: 120; vh: 120
            strokePath: Glyphs.pylon
            strokeWidth: 8
            color: Theme.watermark
        }
        Text {
            visible: !Player.hasMedia
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.08
            text: qsTr("Press Ctrl+O to open a file, or drop it here")
            color: Theme.textDim
            font.pixelSize: Theme.fontBase
        }

    }

    // la vidéo se déplace : plein cadre dans le lecteur, dans la carte du mini-lecteur sinon
    readonly property bool videoShown: Player.hasMedia && (win.inPlayer || mini.visible)
    readonly property real vx: win.inPlayer ? stage.x : mini.x + mini.previewX * mini.scale
    readonly property real vy: win.inPlayer ? stage.y : mini.y + mini.previewY * mini.scale
    readonly property real vw: win.inPlayer ? stage.width : mini.previewW * mini.scale
    readonly property real vh: win.inPlayer ? stage.height : mini.previewH * mini.scale

    MusicView {
        z: 3
        anchors.fill: parent
        visible: win.musicShown
        art: win.art
        title: win.trackTitle + (win.trackArtist !== "" ? " - " + win.trackArtist : "")
        leftRoom: win.leftShown ? leftPanel.width : 0
    }
    VideoItem {
        id: video
        objectName: "video"
        z: 3
        visible: win.videoShown && (win.inPlayer ? !win.musicShown : !mini.music)
        x: win.vx; y: win.vy; width: win.vw; height: win.vh
        flip: Settings.data.flip; turn: Settings.data.turn; zoomBy: Settings.data.zoom; edges: Settings.data.edges
        cropRatio: { var c = String(Settings.data.crop).split(":"); return c.length === 2 ? Number(c[0]) / Number(c[1]) : 0 }
    }
    Corners { z: 3; leftSide: !win.leftShown; visible: win.inPlayer && Player.hasMedia && !win.fullscreen && !win.musicShown; x: stage.x; y: stage.y; width: stage.width; height: stage.height }
    Corners { z: 3; visible: !win.inPlayer && video.visible; r: Theme.radiusInner; color: Theme.track; x: video.x; y: video.y; width: video.width; height: video.height }
    MouseArea {
        z: 4
        visible: win.inPlayer                  // dans la bibliothèque, c'est la carte du mini-lecteur qui reçoit la souris
        enabled: !bars.editing
        x: win.vx; y: win.vy; width: win.vw; height: win.vh
        cursorShape: (win.fullscreen && win.curHidden) ? Qt.BlankCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (m) => { if (m.button === Qt.RightButton) { win.openContext(m.x + x, m.y + y); return }
                     if (win.panelOpen) { win.panelOpen = false; return }        // clic en dehors du panneau : il se ferme, la vidéo continue
                     if (win.edgeMode && !win.uiBusy) { win.uiShown = false; win.uiTop = false; win.uiBottom = false }
                     win.mouseAct(Settings.data.clickAction) }
        onDoubleClicked: (m) => { if (m.button === Qt.LeftButton) win.mouseAct(Settings.data.doubleAction) }
        onWheel: (w) => {
            var side = Math.abs(w.angleDelta.x) > Math.abs(w.angleDelta.y), n = side ? w.angleDelta.x : w.angleDelta.y
            if (n !== 0) win.wheelAct(side ? Settings.data.hwheelAction : Settings.data.wheelAction, (n > 0) !== Settings.data.wheelReverse ? 1 : -1)
        }
    }

    MiniPlayer {
        id: mini
        z: 2
        visible: !win.inPlayer && Player.hasMedia
        transformOrigin: Item.TopLeft
        scale: Math.min(1, win.height * 0.55 / height, win.width * 0.4 / width)       // petite fenêtre : il laisse voir la barre d'outils
        readonly property var about: Library.about(Player.path)
        title: Player.title
        folderName: { var p = Player.path.replace(/\\/g, "/").split("/"); return p.length > 1 && Player.path.indexOf("://") < 0 ? p[p.length - 2] : "" }
        artist: music ? win.trackArtist : ""
        cover: about.thumb || (music && win.art.cover) || ""
        music: win.isAudio(Player.path)
        position: Player.position
        onOpened: win.screen = "player"
        onQueueClicked: { win.screen = "player"; win.openPanel("queue") }
        onDropped: win.snapMini(true)
    }
    // le mini-lecteur se range en bas, à gauche ou à droite, et suit le redimensionnement
    property bool miniLeft: false
    function snapMini(fromDrag) {
        if (fromDrag) miniLeft = mini.x + mini.width * mini.scale / 2 < width / 2
        var x = miniLeft ? 6 * Theme.s : width - mini.width * mini.scale - 6 * Theme.s
        miniMove.stop()
        if (fromDrag) { miniMove.to = x; miniMove.restart() } else mini.x = x
        mini.y = height - mini.height * mini.scale - 6 * Theme.s
    }
    NumberAnimation { id: miniMove; target: mini; property: "x"; duration: 200; easing.type: Easing.OutCubic }
    readonly property real miniScale: Theme.s * mini.scale
    onMiniScaleChanged: snapMini(false)
    onWidthChanged: { keepPlace(); snapMini(false) }
    onHeightChanged: { keepPlace(); snapMini(false) }
    Component.onCompleted: { begin(); if (openMenu === "miniLeft") miniLeft = true; snapMini(false); GlobalKeys.apply(Hotkeys.globals) }

    LeftPanel {
        id: leftPanel
        z: 11
        shown: win.leftShown
        y: 40 * Theme.s; height: win.height - y - controlBar.height       // de la barre du haut à la barre de contrôle
        playingPath: Player.path
        music: win.musicShown
        onCloseRequested: win.leftOpen = false
        onAct: (what, a, b) => win.libAct(what, a, b)
        onDropped: (x, y, paths) => win.dropMedia(x, y, paths)
    }
    NewPlaylistDialog { id: playlistDialog }
    AddSubtitlesDialog {
        id: subsDialog
        property string before: ""
        onAboutToShow: before = JSON.stringify(Library.subtitles_for(Player.path))
        onAdded: {
            if (JSON.stringify(Library.subtitles_for(Player.path)) !== before) Player.refreshSubtitles()
            win.reloadCues(); sidePanel.reloadSoon(); win.osd(qsTr("Subtitles added"))
        }
    }
    Timer { running: openMenu === "newpl"; interval: 1000; onTriggered: playlistDialog.start([]) }
    Timer { running: openMenu === "subs"; interval: 1000; onTriggered: subsDialog.forFolder(Library.folderOf(Library.mediaIn(Library.folders()[0])[0])) }
    Timer { running: openMenu === "subsFile"; interval: 1000; onTriggered: subsDialog.forFile(Library.mediaIn(Library.folders()[0])[0]) }
    Timer { running: openMenu === "keys"; interval: 1000; onTriggered: keysDialog.open() }
    FileDialog {
        id: listFiles
        property int list: 0
        title: qsTr("Add files to the playlist")
        fileMode: FileDialog.OpenFiles
        nameFilters: fileDialog.nameFilters
        onAccepted: { for (var i = 0; i < selectedFiles.length; i++) Library.addToPlaylist(list, selectedFiles[i].toString()) }
    }
    FileDialog {
        id: exportDialog
        property int list: 0
        title: qsTr("Export Playlist")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "m3u8"
        nameFilters: [qsTr("Playlists") + " (*.m3u8)"]
        onAccepted: win.osd(Library.exportPlaylist(list, selectedFile.toString()) ? qsTr("Playlist exported") : qsTr("The playlist could not be saved"))
    }

    SidePanel {
        id: sidePanel
        z: 5
        open: win.panelOpen
        visible: win.inPlayer && win.panelT > 0.01
        opacity: win.panelT
        x: win.width - width - 20 * Theme.s
        y: win.height - controlBar.height - 20 * Theme.s - height          // 20 au-dessus de la barre
        room: win.height - controlBar.height - 80 * Theme.s
        bookmarks: { var n = Player.title.replace(/\.[A-Za-z0-9]{2,4}$/, ""); return win.marks.map((m, i) => [m[0], m[1], n + " " + (i + 1)]) }
        onAddSubtitles: if (Player.hasMedia) subsDialog.forFile(Player.path)
        onAddFiles: queueDialog.open()
        onAddBookmark: win.addBookmark()
        onRemoveBookmark: (id) => win.removeBookmark(id)
        onAdvanced: (page) => win.openPage(page)
        onSleepOver: win.osd(qsTr("Sleep timer: paused"))
    }
    FileDialog {
        id: queueDialog
        title: qsTr("Add files to the queue")
        fileMode: FileDialog.OpenFiles
        nameFilters: fileDialog.nameFilters
        onAccepted: Player.addToQueue(selectedFiles.map(f => f.toString()))
    }
    // statistiques de lecture, à gauche de l'image (le design n'en montre que l'interrupteur)
    Rectangle {
        id: stats
        property var rows: []
        z: 5
        visible: win.inPlayer && Player.hasMedia && Settings.data.showStats === true && rows.length > 0
        x: stage.x + 20 * Theme.s; y: stage.y + 20 * Theme.s
        width: 260 * Theme.s; height: (rows.length * 24 + 24) * Theme.s
        radius: Theme.radiusPanel; color: Theme.panelBg
        Timer { running: win.inPlayer && Settings.data.showStats === true; repeat: true; triggeredOnStart: true; interval: 1000; onTriggered: stats.rows = Player.stats() }
        Repeater {
            model: stats.rows
            Item {
                required property var modelData
                required property int index
                x: 16 * Theme.s; y: (12 + 24 * index) * Theme.s; width: 228 * Theme.s; height: 24 * Theme.s
                PText { anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; color: Theme.textDim }
                PText { anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; text: modelData[1] }
            }
        }
    }

    ControlBar {
        id: controlBar
        z: 10
        info: bars
        editor: customizer
        lined: bars.editing || (win.leftShown && bars.shown.upper.length > 0)
        opacity: (win.edgeMode ? win.uiBottom : win.uiShown) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        visible: win.inPlayer && opacity > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        onCustomize: win.openPage("customize")
    }
    function skip(ms) { Player.seekBy(ms); osd((ms < 0 ? "−" : "+") + Math.abs(ms) / 1000 + " s") }
    function showTab(tab) { if (panelOpen && sidePanel.tab === tab) panelOpen = false; else openPanel(tab) }
    function barAction(id) {
        switch (id) {
        case "play": Player.toggle(); break
        case "prev": Player.previous(); break
        case "next": Player.next(); break
        case "mute": Player.toggleMute(); break
        case "backward15": skip(-15000); break
        case "forward15": skip(15000); break
        case "backward10": skip(-10000); break
        case "forward10": skip(10000); break
        case "replay": Player.seek(0); if (!Player.playing) Player.toggle(); break
        case "stop": Player.stop(); break
        case "shuffle": Player.toggleShuffle(); osd(Player.shuffled ? qsTr("Shuffle on") : qsTr("Shuffle off")); break
        case "repeat": Player.toggleRepeat(); osd(Player.repeat ? qsTr("Repeat on") : qsTr("Repeat off")); break
        case "snapshot": var shot = video.snapshot(Player.title); osd(shot !== "" ? qsTr("Snapshot saved in %1").arg(shot) : qsTr("There is no picture to save")); break
        case "pip": togglePip(); break
        case "zoom": showTab("video"); break
        case "bookmarks": case "chapters": showTab(id); break
        case "rightbar": if (panelOpen) panelOpen = false; else openPanel(sidePanel.tab); break
        case "quit": Qt.quit(); break
        case "prefs": openPage("general"); break
        case "home": openFull("home", false); break
        case "playlists": openLeft("playlists"); break
        case "favorite": if (Player.path !== "") osd(Library.toggleFavorite(Player.path) ? qsTr("Added to Favorites") : qsTr("Removed from Favorites")); break
        case "bookmark": addBookmark(); break
        case "menu": openMainMenu(); break
        case "sidebar": toggleLeft(); break
        case "folder": openFull(leftPanel.browser.placeOf(Player.path), false); break
        case "minimize": showMinimized(); break
        case "maximize": if (visibility === Window.Maximized) showNormal(); else showMaximized(); break
        case "fullscreen": toggleFull(); break
        case "close": close(); break
        default: togglePanel(id)              // audio, subs, speed, settings, queue
        }
    }

    // --- survol de la barre de lecture ---
    property real hoverSec: -1
    property real hoverX: 0
    property string hoverImage: ""
    property string hoverText: ""
    function hoverSeek(sec, x) {
        hoverSec = sec; hoverX = x
        if (sec < 0) { hoverImage = ""; return }
        var u = music ? "" : Preview.thumb(Player.path, sec, Player.duration)
        if (u !== "") hoverImage = u           // sinon l'image précédente reste jusqu'à l'arrivée de la bonne
        hoverText = ""
        if (bars.syncOn) {
            var d = Player.subtitleDelay / 1000
            for (var i = 0; i < barCues.length; i++) if (sec >= barCues[i][0] + d && sec <= barCues[i][1] + d) { hoverText = barCues[i][2]; break }
        }
    }
    property var wave: []
    function isAudio(path) { return audioExt.indexOf("." + path.split(".").pop().toLowerCase()) >= 0 }
    function loadWave() {
        wave = isAudio(Player.path) ? Preview.wave(Player.path) : []      // forme d'onde pour la musique, comme barre/music
    }
    // mode musique ; un effet visuel choisi dans les réglages prend la place de la pochette
    readonly property bool music: isAudio(Player.path)
    readonly property bool musicShown: inPlayer && Player.hasMedia && music && !Settings.data.visualizer
    property var art: ({})
    readonly property string trackTitle: music && art.title ? art.title : Player.title.replace(/\.[A-Za-z0-9]{2,4}$/, "")
    readonly property string trackArtist: music && art.artist ? art.artist : ""
    function loadArt() {
        var found = isAudio(Player.path) ? Preview.cover(Player.path) : ({})
        if (isAudio(Player.path) && found.cover === undefined) {      // en attendant : ce que la bibliothèque en sait déjà
            var known = Library.about(Player.path)
            found = { title: known.title, artist: known.artist }
            if (known.thumb !== "") found.cover = known.thumb
        }
        art = found
    }
    Connections {
        target: Preview
        function onCoverReady(path, found) { if (path === Player.path) win.art = found }
        function onThumbReady(path, sec, url) { if (path === Player.path && win.hoverSec >= sec && win.hoverSec < sec + Math.max(1, Math.ceil(Player.duration / 240))) win.hoverImage = url }
        function onWaveReady(path, levels) { if (path === Player.path) win.wave = levels }
    }
    SeekThumb {
        z: 30
        visible: win.hoverSec >= 0 && controlBar.visible && !win.uiMenuOpen
        source: win.hoverImage
        caption: win.hoverText
        time: win.fmt(win.hoverSec)
        x: Math.max(8 * Theme.s, Math.min(win.width - width - 8 * Theme.s, win.hoverX - width / 2))
        y: win.height - controlBar.height + controlBar.seekTop - 6 * Theme.s - height
    }

    // --- menu « … » et clic droit ---
    readonly property bool uiMenuOpen: mainMenu.visible || contextMenu.visible || leftPanel.menu.visible || library.menu.visible
    readonly property bool keysFree: !uiMenuOpen && !openDlg.visible && !bars.editing && !profileDialog.visible && !settingsDialog.visible && !confirmDialog.visible && !showOnboarding && !aboutDialog.visible && !playlistDialog.visible && !subsDialog.visible && !keysDialog.visible
    function profileItems() {
        var out = profiles.names().map(n => ({ id: "profile:" + n, text: profiles.label(n), icon: "", on: n === profiles.current, second: profiles.own(n) ? "dropProfile:" + n : undefined }))
        return out.concat([{ sep: true }, { id: "newProfile", text: qsTr("New"), icon: "add" }])
    }
    function recentItems() {
        var r = Library.recent(10)
        return r.length ? r.map(f => ({ id: "file:" + f[0], text: f[1] })) : [{ id: "", text: qsTr("Nothing yet"), enabled: false }]
    }
    function openMainMenu() {
        mainMenu.items = [
            { id: "open", text: qsTr("Open File(s)"), icon: "file_duo", key: Hotkeys.text("open") },
            { id: "folder", text: qsTr("Open Folder"), icon: "folder_duo", key: Hotkeys.text("folder") },
            { id: "recent", text: qsTr("Open Recent"), icon: "recent_duo", items: recentItems() },
            { sep: true },
            { id: "profile", text: qsTr("Profile (%1)").arg(profiles.label(profiles.current)), icon: "profile_duo", items: profileItems() },
            { id: "keys", text: qsTr("Keyboard Shortcuts"), icon: "hotkeys_duo" },
            { id: "page:customize", text: qsTr("Customize Player"), icon: "paint_duo" },
            { id: "stream", text: qsTr("Open Network Stream"), icon: "streaming_duo", key: Hotkeys.text("stream") },
            { id: "page:general", text: qsTr("Settings"), icon: "settings_duo", key: Hotkeys.text("settings") },
            { id: "about", text: qsTr("About Pylon"), icon: "info_duo", key: Hotkeys.text("about") }]
        mainMenu.open()
        // le menu s'ouvre sous son bouton, ou au-dessus quand on l'a mis dans une barre du bas
        var row = inPlayer ? [controlBar.row, controlBar.upperRow].find(r => r.visible && r.slotOf("menu")) : undefined
        mainMenu.x = row ? Math.max(10 * Theme.s, Math.min(width - mainMenu.width, (row.slotOf("menu").x - 10) * Theme.s)) : 10 * Theme.s
        mainMenu.y = row ? height - controlBar.height - mainMenu.height : titleBar.height
    }
    function choice(id, text, on) { return { id: id, text: text, icon: "", on: on } }
    function openContext(x, y) {
        var has = Player.hasMedia
        var tracks = (kind, list) => list.map(t => choice(kind + ":" + t.id, t.name, t.current))
        var speeds = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2].map(v => choice("rate:" + v, v === 1 ? qsTr("Normal speed") : v + "×", Math.abs(Player.rate - v) < 0.01))
        var ratios = ["", "16:9", "4:3", "1:1", "21:9"].map(v => choice("ratio:" + v, v === "" ? qsTr("Original ratio") : v, Settings.data.aspect === v))
        var lists = Library.playlists().map(p => ({ id: "list:" + p.id, text: p.name, icon: "" }))
        contextMenu.items = [
            { id: "play", text: Player.playing ? qsTr("Pause") : qsTr("Play"), icon: "playback_duo", key: Hotkeys.text("play"), enabled: has },
            { id: "stop", text: qsTr("Stop"), icon: "stop_duo", key: Hotkeys.text("stop"), enabled: has },
            { id: "prev", text: qsTr("Previous Item"), icon: "previous_duo", key: Hotkeys.text("prev"), enabled: has },
            { id: "next", text: qsTr("Next Item"), icon: "next_duo", key: Hotkeys.text("next"), enabled: has },
            { sep: true },
            { id: "hide", text: uiHidden ? qsTr("Show UI") : qsTr("Hide UI"), icon: "ui", key: Hotkeys.text("hide") },
            { sep: true },
            { id: "playback", text: qsTr("Playback"), icon: "playback_selected_duo", enabled: has, items: speeds.concat([{ sep: true }, { id: "frame", text: qsTr("Next frame"), icon: "", key: Hotkeys.text("frame") }, { id: "bookmark", text: qsTr("Add bookmark"), icon: "bookmarks_duo", key: Hotkeys.text("bookmark") }]) },
            { id: "video", text: qsTr("Video"), icon: "video_duo", items: ratios.concat([{ sep: true }, { id: "full", text: qsTr("Fullscreen"), icon: "", key: Hotkeys.text("fullscreen"), on: fullscreen }, { id: "pip", text: qsTr("Picture in picture"), icon: "", on: pip }]) },
            { id: "audio", text: qsTr("Audio"), icon: "audio_duo", enabled: has, items: tracks("atrack", Player.audioTracksNamed()).concat([{ sep: true }, { id: "mute", text: qsTr("Mute"), icon: "", key: Hotkeys.text("mute"), on: Player.volume <= 0 }]) },
            { id: "subtitle", text: qsTr("Subtitle"), icon: "subtitles_duo", enabled: has, items: tracks("strack", Player.subtitleTracksNamed()).concat([{ sep: true }, { id: "addsub", text: qsTr("Add subtitle file"), icon: "add" }]) },
            { sep: true },
            { id: "more", text: qsTr("More Settings"), icon: "settings_duo", items: [["general", qsTr("General")], ["interface", qsTr("Interface")], ["controls", qsTr("Controls")], ["playback", qsTr("Playback")], ["video", qsTr("Video")], ["audio", qsTr("Audio")], ["subtitles", qsTr("Subtitles")], ["library", qsTr("Library")]].map(p => ({ id: "page:" + p[0], text: p[1] })) },
            { id: "playlist", text: qsTr("Playlist"), icon: "playlist_duo", items: [{ id: "queue", text: qsTr("Show queue"), icon: "", key: Hotkeys.text("queue"), on: panelIcon === "queue" }].concat(lists.length ? [{ sep: true }] : [], lists) },
            { id: "media", text: qsTr("Open Media"), icon: "file_duo", items: [{ id: "open", text: qsTr("Open File(s)"), icon: "file_duo" }, { id: "folder", text: qsTr("Open Folder"), icon: "folder_duo" }, { id: "stream", text: qsTr("Open Network Stream"), icon: "streaming_duo" }] },
            { id: "quit", text: qsTr("Quit Pylon"), icon: "quit_duo", key: Hotkeys.text("quit") }]
        contextMenu.x = Math.max(0, Math.min(x, width - contextMenu.width))
        contextMenu.y = Math.max(0, Math.min(y, height - contextMenu.height))
        contextMenu.open()
        contextMenu.y = Math.max(0, Math.min(y, height - contextMenu.height))
    }
    function openPage(p) {
        if (p === "customize") { startCustomize(); return }
        settingsDialog.go(p); settingsDialog.open()
    }
    // personnaliser les barres se fait sur le lecteur, fenêtre normale ; on revient ensuite où l'on était
    property string cameFrom: ""
    function startCustomize() {
        if (bars.editing) return
        cameFrom = screen
        if (fullscreen) showNormal()
        if (pip) togglePip()
        uiHidden = false; panelOpen = false; leftOpen = false; screen = "player"; uiShown = true
        customizer.start()
    }
    function begin() {
        restorePlace(); if (onTop) raiseFlag()
        if (startSettings !== "") openPage(startSettings)
        if (Settings.data.updates && shotPath === "") System.checkUpdate()
    }
    function menuAction(id) {
        var i = id.indexOf(":"), k = i < 0 ? id : id.slice(0, i), v = i < 0 ? "" : id.slice(i + 1)
        switch (k) {
        case "open": openFile(); break
        case "folder": playFolderDialog.open(); break
        case "stream": openDialog(); break
        case "file": playMedia(v); break
        case "profile": profiles.apply(v); break
        case "newProfile": profileDialog.start(profiles.names()); break
        case "dropProfile": confirmDialog.ask(qsTr("The profile “%1” will be deleted.").arg(v), qsTr("Delete"), () => profiles.remove(v)); break
        case "page": openPage(v); break
        case "about": aboutDialog.open(); break
        case "play": Player.toggle(); break
        case "stop": Player.stop(); break
        case "prev": Player.previous(); break
        case "next": Player.next(); break
        case "hide": uiHidden = !uiHidden; break
        case "rate": Player.setRate(Number(v)); break
        case "frame": Player.nextFrame(); break
        case "bookmark": addBookmark(); break
        case "ratio": Settings.set("aspect", v); break
        case "full": toggleFull(); break
        case "pip": togglePip(); break
        case "atrack": Player.setAudioTrack(Number(v)); break
        case "strack": Player.setSubtitleTrack(Number(v)); break
        case "mute": Player.toggleMute(); break
        case "addsub": subsDialog.forFile(Player.path); break
        case "keys": keysDialog.open(); break
        case "queue": togglePanel("queue"); break
        case "list": var l = Library.playlistPaths(Number(v)); if (l.length) playMedia(l[0], l); break
        case "quit": Qt.quit(); break
        }
    }
    PMenu { id: mainMenu; modal: true; dim: false; maxHeight: win.height - titleBar.height - 54 * Theme.s; onPicked: (id) => win.menuAction(id) }
    PMenu { id: contextMenu; modal: true; dim: false; menuWidth: 292; onPicked: (id) => win.menuAction(id) }
    AboutDialog { id: aboutDialog; version: appVersion; engine: engineVersion }
    FolderDialog {
        id: playFolderDialog
        title: qsTr("Open Folder")
        onAccepted: { var l = Library.mediaIn(selectedFolder.toString()); if (l.length) win.playMedia(l[0], l); else win.osd(qsTr("No media in this folder")) }
    }


    // --- clavier ---
    PButton {
        visible: win.inPlayer && win.resumeAt > 0 && Player.hasMedia
        z: 20; kind: "solid"
        x: stage.x + 48 * Theme.s; y: win.height - controlBar.height - 20 * Theme.s - height           // 20 au-dessus de la barre, comme les panneaux
        width: implicitContentWidth + 32 * Theme.s
        text: qsTr("Continue at %1?").arg(win.fmtTime(win.resumeAt))
        onClicked: { if (Player.duration > 0) Player.seek(win.resumeAt / Player.duration); win.resumeAt = 0 }
    }
    // message à l'écran quand on utilise un raccourci
    property string osdText: ""
    property string osdLast: ""
    property real osdBar: -1          // 0 à 1 : jauge sous le message (volume)
    property string osdKey: ""         // touche à l'origine du message : « V · Subtitles: English »
    function osd(t, bar) {
        if (osdKey !== "") t = osdKey + " · " + t
        osdText = t; osdLast = t; osdBar = (bar === undefined ? -1 : bar); osdTimer.restart() }
    function stepVolume(d) {
        var v = Math.max(0, Math.min(topVolume, Player.volume + d))
        Player.setVolume(v)
        osd(qsTr("Volume %1 %").arg(Math.round(v * 100)), v / topVolume)
    }
    readonly property real topVolume: Settings.data.maxVolume / 100
    readonly property real volumeStep: Settings.data.volumeStep / 100
    function mouseAct(what) {
        switch (what) {
        case "play": Player.toggle(); break
        case "fullscreen": toggleFull(); break
        case "mute": Player.toggleMute(); osd(qsTr("Mute")); break
        case "hide": uiHidden = !uiHidden; break
        }
    }
    function wheelAct(what, d) {
        if (what === "volume") stepVolume(d * volumeStep)
        else if (what === "seek") runKey("seek:" + d * 10)
    }
    // volume retenu pour le prochain lancement
    readonly property real heard: Player.volume
    onHeardChanged: if (heard > 0) heardTimer.restart()
    Timer { id: heardTimer; interval: 1000; onTriggered: if (win.heard > 0) Settings.set("lastVolume", win.heard) }
    Connections {
        target: Player
        function onMessage(text) { if (Settings.data.confirm) confirmDialog.tell(text); else win.osd(text) }
        function onFinished() {
            if (Settings.data.whenDone === "quit") Qt.quit()
            else if (Settings.data.whenDone === "library") { if (win.fullscreen) win.showNormal(); win.showLibrary() }
        }
    }
    Connections {
        target: System
        function onUpdate(version) { win.osd(qsTr("Pylon %1 is available on GitHub").arg(version)) }
        function onOpened(paths) {      // un autre lancement de Pylon nous confie ses fichiers
            if (win.visibility === Window.Minimized) win.showNormal()
            win.raise(); win.requestActivate()
            if (!paths.length) return
            if (Settings.data.oneEnqueue && Player.hasMedia) { Player.addToQueue(paths); win.osd(qsTr("Added to the queue")) } else win.playMedia(paths[0], paths)
        }
    }
    Connections {
        target: Prefs
        function onShortcuts() { keysDialog.open() }
        function onAsk(text, action, fn) { confirmDialog.ask(text, action, fn) }
    }
    Timer { id: osdTimer; interval: 1200; onTriggered: win.osdText = "" }
    Rectangle {
        opacity: win.osdText !== "" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        visible: opacity > 0
        z: 160; x: win.inPlayer ? stage.x + (stage.width - width) / 2 : (win.width - width) / 2; y: 120 * Theme.s
        width: Math.max(ot.implicitWidth + 48 * Theme.s, win.osdBar >= 0 ? 256 * Theme.s : 0); height: (win.osdBar >= 0 ? 78 : 58) * Theme.s; radius: Theme.radiusPanel
        color: Theme.osdBg
        Rectangle { visible: win.osdBar >= 0; x: 24 * Theme.s; y: parent.height - 20 * Theme.s; width: parent.width - 2 * x; height: 6 * Theme.s; radius: height / 2; color: Theme.osdTrack
                    Rectangle { width: parent.width * Math.max(0, Math.min(1, win.osdBar)); height: parent.height; radius: height / 2; color: win.osdBar > 0.5 ? Theme.osdOver : Theme.accent } }
        PText { id: ot; anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(29 * Theme.s - height / 2); text: win.osdLast; color: Theme.osdText; font.pixelSize: Theme.fontTitle }
    }
    function keyReady(when) { return keysFree && (when === "any" || when === "player" && inPlayer || when === "library" && !inPlayer || when === "media" && Player.hasMedia) }
    // Échap ne prend la main que s'il a quelque chose à fermer
    readonly property bool closable: panelOpen || fullscreen || uiHidden
    Instantiator {
        model: Hotkeys.active
        delegate: Shortcut {
            required property var modelData
            sequence: modelData.seq
            enabled: win.keyReady(modelData.when) && (modelData.id !== "escape" || win.closable)
            onActivated: { win.osdKey = Hotkeys.label(modelData.seq); Qt.callLater(function () { win.osdKey = "" }); win.runKey(modelData.id) }
        }
    }
    readonly property string globalStamp: JSON.stringify(Hotkeys.globals)
    onGlobalStampChanged: GlobalKeys.apply(Hotkeys.globals)
    Connections {
        target: GlobalKeys
        function onPressed(id) { var r = Hotkeys.rows.find(k => k.id === id); if (r && !win.showOnboarding && (r.when !== "media" || Player.hasMedia) && (r.when !== "player" || win.inPlayer || Player.hasMedia)) win.runKey(id) }
        function onRefused(keys) { win.osd(qsTr("Already used by another program: %1").arg(keys.map(k => Hotkeys.label(k)).join(", "))) }
    }
    function runKey(id) {
        var v = Number(id.split(":")[1])
        switch (id.split(":")[0]) {
        case "play": Player.toggle(); osd(Player.playing ? qsTr("Play") : qsTr("Pause")); break
        case "stop": Player.stop(); break
        case "fullscreen": toggleFull(); break
        case "escape": if (panelOpen) panelOpen = false; else if (fullscreen) showNormal(); else uiHidden = false; break      // d'abord ce qui est au-dessus
        case "time": osd(fmtTime(Player.position * Player.duration) + " / " + fmtTime(Player.duration)); break
        case "controls": if (edgeMode) { uiPinned = !uiPinned; uiTop = uiBottom = uiShown = uiPinned } break
        case "next": Player.next(); osd(qsTr("Next")); break
        case "prev": Player.previous(); osd(qsTr("Previous")); break
        case "frame": osd(Player.nextFrame()); break
        case "frameBack": osd(Player.prevFrame()); break
        case "seek":        // 3, 10, 60 et 300 : les quatre sauts réglables (Controls > Skip Amounts)
            var at = [3, 10, 60, 300].indexOf(Math.abs(v)), by = at < 0 ? Math.abs(v) : Settings.data.skips[at]
            Player.seekBy((v < 0 ? -1 : 1) * by * 1000); osd((v < 0 ? "−" : "+") + (by % 60 === 0 ? by / 60 + " min" : by + " s")); break
        case "slower": stepRate(-1); break
        case "normal": Player.setRate(1.0); osd(qsTr("Speed %1×").arg(1)); break
        case "faster": stepRate(1); break
        case "bookmark": addBookmark(); break
        case "volUp": stepVolume(volumeStep); break
        case "volDown": stepVolume(-volumeStep); break
        case "mute": Player.toggleMute(); osd(qsTr("Mute")); break
        case "audio": osd(qsTr("Audio: %1").arg(Player.cycleTrack("audio"))); break
        case "subs": osd(qsTr("Subtitles: %1").arg(Player.cycleTrack("subs"))); break
        case "audioEarlier": case "audioLater": Player.setAudioDelayMs(Player.audioDelay + (id === "audioLater" ? 50 : -50)); osd(qsTr("Audio delay %1 s").arg((Player.audioDelay / 1000).toFixed(2))); break
        case "subsEarlier": case "subsLater": Player.setSubtitleDelayMs(Player.subtitleDelay + (id === "subsLater" ? 50 : -50)); osd(qsTr("Subtitle delay %1 s").arg((Player.subtitleDelay / 1000).toFixed(2))); break
        case "aspect": var o = ["", "16:9", "4:3", "1:1", "21:9"], n = o[(o.indexOf(Settings.data.aspect) + 1) % o.length]; Settings.set("aspect", n); osd(qsTr("Aspect ratio: %1").arg(n === "" ? qsTr("Original") : n)); break
        case "open": openFile(); break
        case "folder": playFolderDialog.open(); break
        case "stream": openDialog(); break
        case "left": toggleLeft(); break
        case "queue": togglePanel("queue"); break
        case "hide": uiHidden = !uiHidden; break
        case "back": library.back(); break
        case "forward": library.browser.forward(); break
        case "settings": openPage("general"); break
        case "about": aboutDialog.open(); break
        case "quit": Qt.quit(); break
        }
    }
    function stepRate(d) {
        var r = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 4.0], i = 3, best = 99
        for (var k = 0; k < r.length; k++) if (Math.abs(r[k] - Player.rate) < best) { best = Math.abs(r[k] - Player.rate); i = k }
        var n = r[Math.max(0, Math.min(r.length - 1, i + d))]
        Player.setRate(n); osd(qsTr("Speed %1×").arg(n))
    }

    FileDialog {
        id: fileDialog
        title: qsTr("Open File(s)")
        nameFilters: [qsTr("Videos and music") + " (" + mediaGlobs + " *.m3u *.m3u8)", qsTr("All files") + " (*)"]
        onAccepted: win.playMedia(selectedFile.toString())
    }

    OpenDialog {
        id: openDlg
        onStreams: (text, name) => { win.osd(qsTr("Opening the stream…")); Library.openStreams(text, name) }
    }
    ShortcutsDialog { id: keysDialog }
    Connections {
        target: Library
        function onStreamsReady(id, paths) { win.playMedia(paths[0], paths); win.openLeft("playlists") }
    }

    DropArea {
        anchors.fill: parent
        enabled: win.keysFree           // une fenêtre de dialogue a ses propres zones
        onDropped: (d) => {
            if (!d.hasUrls) return
            var p = mapToItem(sidePanel, d.x, d.y)       // déposé sur la file : ajouté à la suite
            if (sidePanel.visible && sidePanel.tab === "queue" && sidePanel.contains(p)) Player.addToQueue(d.urls.map(u => u.toString()))
            else win.playMedia(d.urls[0].toString())
        }
    }

    // --- clavier ---
    // barres cachées (plein écran, masquage automatique) : Tab les fait d'abord revenir les barres, puis s'y pose
    FocusKeys {
        id: focusKeys
        home: win.contentItem
        before: (forward) => { if (!win.inPlayer || win.uiShown) return false
                               barsBack.forward = forward; win.keyReveal = true; win.uiTop = win.uiBottom = win.uiShown = true; barsBack.restart(); return true }
    }
    property bool keyReveal: false
    Timer { id: barsBack; property bool forward: true; interval: 80; onTriggered: { focusKeys.go(forward); win.keyReveal = false } }
    FocusRing {}
    Binding { target: Focus; property: "fence"; value: win.showOnboarding ? onboarding : null }
    Timer {                                // la souris a repris la main : le cadre s'efface
        running: Focus.on; repeat: true; interval: 100
        property var from: null
        onRunningChanged: from = null
        onTriggered: { var p = PointerInfo.pos(); if (from === null) from = p; else if (Math.abs(p[0] - from[0]) + Math.abs(p[1] - from[1]) > 3) Focus.on = false }
    }
    readonly property bool keyOnBars: Focus.shown && (Focus.within(Focus.item, titleBar) || Focus.within(Focus.item, controlBar))
    onKeyOnBarsChanged: if (keyOnBars) uiTop = uiBottom = uiShown = true

    // outil de vérification : capture de la fenêtre (lancé avec --shot)
    Timer {
        running: shotPath !== ""
        interval: shotDelay
        onTriggered: win.contentItem.grabToImage(function (r) {
            r.saveToFile(shotPath)
            console.log("capture: " + shotPath + " " + win.width + "x" + win.height
                        + " etat=" + Player.state + " pos=" + Player.position.toFixed(3)
                        + " duree=" + Player.duration.toFixed(1) + " audio=" + Player.audioTracks().length + " sub=" + Player.subtitleTracks().length + " images=" + video.frames)
            Qt.quit()
        })
    }

    // redimensionnement par les bords (la fenêtre n'a plus le cadre de Windows)
    component ResizeEdge: MouseArea {
        property int edges: 0
        enabled: win.visibility === Window.Windowed
        hoverEnabled: true
        onPressed: win.startSystemResize(edges)
    }
    ResizeEdge { edges: Qt.LeftEdge; x: 0; y: 6; width: 5; height: parent.height - 12; cursorShape: Qt.SizeHorCursor }
    ResizeEdge { edges: Qt.RightEdge; x: parent.width - 5; y: 6; width: 5; height: parent.height - 12; cursorShape: Qt.SizeHorCursor }
    ResizeEdge { edges: Qt.TopEdge; x: 6; y: 0; width: parent.width - 12; height: 4; cursorShape: Qt.SizeVerCursor }
    ResizeEdge { edges: Qt.BottomEdge; x: 6; y: parent.height - 5; width: parent.width - 12; height: 5; cursorShape: Qt.SizeVerCursor }
    ResizeEdge { edges: Qt.LeftEdge | Qt.TopEdge; x: 0; y: 0; width: 6; height: 6; cursorShape: Qt.SizeFDiagCursor }
    ResizeEdge { edges: Qt.RightEdge | Qt.BottomEdge; x: parent.width - 6; y: parent.height - 6; width: 6; height: 6; cursorShape: Qt.SizeFDiagCursor }
    ResizeEdge { edges: Qt.RightEdge | Qt.TopEdge; x: parent.width - 6; y: 0; width: 6; height: 6; cursorShape: Qt.SizeBDiagCursor }
    ResizeEdge { edges: Qt.LeftEdge | Qt.BottomEdge; x: 0; y: parent.height - 6; width: 6; height: 6; cursorShape: Qt.SizeBDiagCursor }

    Onboarding {
        id: onboarding
        anchors.fill: parent
        host: win
        visible: win.showOnboarding
        onRefused: (t) => win.osd(t)
        step: forceOnboarding > 0 ? forceOnboarding : 0
        onFinished: win.showOnboarding = false
    }
    SettingsDialog { id: settingsDialog }
    Profiles { id: profiles; info: bars }
    ProfileDialog { id: profileDialog; onCreated: (n) => profiles.create(n) }
    CustomizePlayer {
        id: customizer
        anchors.fill: parent
        z: 140
        visible: bars.editing
        info: bars
        rows: [titleBar.row, controlBar.upperRow, controlBar.row]
        onSaved: (l) => profiles.setLayout(l)
        onClosed: win.screen = win.cameFrom
    }
    ConfirmDialog { id: confirmDialog }
}
