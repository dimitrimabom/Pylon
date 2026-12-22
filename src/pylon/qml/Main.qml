import QtQuick
import QtQuick.Window
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import Pylon
import PylonUI

Window {
    id: win
    width: Math.round(1122 * Theme.s)
    height: Math.round(634 * Theme.s)
    minimumWidth: 720
    minimumHeight: 420
    visible: true
    color: edgeMode ? Theme.stageBg : Theme.windowBg
    title: inPlayer && Player.hasMedia ? Player.title : "Pylon"
    flags: Qt.Window | Qt.FramelessWindowHint

    // écran courant : « library » (parcourir) ou « player » (regarder)
    property string screen: startInPlayer ? "player" : "library"
    readonly property bool inPlayer: screen === "player"
    function playMedia(path, paths) {
        resumeAt = Library.savedPosition(path)
        if (Settings.data.resumeMode !== "ask" || !Settings.data.remember) { if (Settings.data.resumeMode === "never" || !Settings.data.remember) resumeAt = 0 }
        if (resumeAt > 0 && Settings.data.resumeMode === "ask") resumeTimer.restart()
        var low = String(path).toLowerCase()
        if (low.endsWith(".m3u") || low.endsWith(".m3u8")) { if (Player.loadM3u(path) > 0) { screen = "player"; poke() } return }
        if (paths && paths.length > 0 && paths.indexOf(path) >= 0) Player.playQueue(paths, paths.indexOf(path))
        else Player.open(path)
        if (Settings.data.speed !== 1.0) Player.setRate(Settings.data.speed)
        Player.setAspect(Settings.data.aspect)
        if (resumeAt > 0 && Settings.data.resumeMode === "always") autoResume.restart()
        if (!Settings.data.autoplay) autoPause.restart()
        screen = "player"
        poke()
    }
    function showLibrary() {
        if (Player.hasMedia && Settings.data.remember) Library.saveProgress(Player.path, Player.position * Player.duration, Player.duration)
        uiShown = true
        screen = "library"
    }

    // interface masquée : plein écran + lecture + souris immobile
    property bool uiShown: true
    readonly property bool fullscreen: win.visibility === Window.FullScreen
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
    readonly property bool edgeMode: inPlayer && fullscreen
    readonly property bool uiBusy: accentPopup.visible || audioMenu.visible || subMenu.visible || speedMenu.visible || held >= 0
    // curseur : visible dès que la souris bouge, caché après 1,5 s d'immobilité en plein écran
    property bool curHidden: false
    Timer { id: cursorTimer; interval: 1500; onTriggered: win.curHidden = true }
    function pointer(y) {
        curHidden = false; cursorTimer.restart()
        if (!edgeMode) { poke(); return }
        var t = y < 62 * Theme.s, b = y > height - 82 * Theme.s
        if (t || b || uiBusy) {
            uiTop = t || uiBusy; uiBottom = b || uiBusy; uiShown = true; edgeTimer.stop()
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
            if (inside && (y < 62 * Theme.s || y > win.height - 82 * Theme.s)) win.pointer(y)
            else if (!win.uiBusy) { edgeTimer.stop(); win.uiShown = false; win.uiTop = false; win.uiBottom = false }
        }
    }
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
            win.flags = win.flags | Qt.WindowStaysOnTopHint
            win.width = 480; win.height = 300
            win.x = Screen.desktopAvailableWidth - 500; win.y = Screen.desktopAvailableHeight - 340
            pip = true
        } else {
            win.flags = win.flags & ~Qt.WindowStaysOnTopHint
            win.x = pipBack.x; win.y = pipBack.y; win.width = pipBack.width; win.height = pipBack.height
            pip = false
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
    onBarPathChanged: barCues = Player.subtitleCues()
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
    function addBookmark() { if (!Player.hasMedia) return; Library.addBookmark(Player.path, Player.position * Player.duration); reloadMarks(); osd("Bookmark " + fmtTime(Player.position * Player.duration)) }
    function removeBookmark(id) { Library.removeBookmark(id); reloadMarks() }
    readonly property string curPath: Player.path
    onCurPathChanged: reloadMarks()
    Timer { id: autoResume; interval: 700; onTriggered: { if (win.resumeAt > 0 && Player.duration > 0) Player.seek(win.resumeAt / Player.duration); win.resumeAt = 0 } }
    Timer { id: autoPause; interval: 500; onTriggered: if (Player.playing) Player.toggle() }
    Connections { target: Settings; function onChanged() { Player.setAspect(Settings.data.aspect) } }
    Timer { id: resumeTimer; interval: 9000; onTriggered: win.resumeAt = 0 }
    property bool showQueue: startPanel === "queue"
    property bool showPanel: startPanel !== "" && startPanel !== "queue"
    property string panelKind: startPanel === "queue" ? "queue" : "panel"
    onShowPanelChanged: if (showPanel) panelKind = "panel"
    onShowQueueChanged: if (showQueue) panelKind = "queue"
    // 0 = fermé, 1 = ouvert ; animé pour que la vidéo et le panneau glissent
    property real panelT: (showPanel || showQueue) ? 1 : 0
    Behavior on panelT { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    // la géométrie de la scène ne s'anime que lors d'un affichage/masquage des barres (pas pendant un redimensionnement)
    property bool animGeom: false
    Timer { id: animGeomTimer; interval: 260; onTriggered: win.animGeom = false }
    onUiShownChanged: { animGeom = true; animGeomTimer.restart() }
    function openFile() { fileDialog.open() }
    function openDialog() { openDlg.open() }

    // réglages -> thème
    readonly property bool sysDark: Qt.styleHints.colorScheme !== Qt.Light
    Binding { target: Theme; property: "accent"; value: Settings.data.accent }
    Binding { target: Theme; property: "light"
              value: Settings.data.theme === "light" || (Settings.data.theme === "system" && !win.sysDark) }
    property bool showSettings: startSettings !== ""
    property bool showOnboarding: forceOnboarding >= 0 || (!Settings.data.onboarded && !startInPlayer && startSection === "home" && shotPath === "")


    Timer {
        id: hideTimer
        interval: Settings.data.hideAfter * 1000
        onTriggered: if (!win.edgeMode && win.inPlayer && (win.fullscreen || Settings.data.autohide === "always") && Settings.data.autohide !== "never" && Player.playing && !accentPopup.visible && !audioMenu.visible && !subMenu.visible && !speedMenu.visible) win.uiShown = false
    }
    Timer { id: holdTimer; interval: 600; onTriggered: win.held = -1 }
    onFullscreenChanged: { if (fullscreen) { uiShown = false; uiTop = false; uiBottom = false } else poke() }

    // au-dessus de tout (z élevé) : voit la souris même au-dessus de la vidéo ou des barres, sans la bloquer
    Item {
        anchors.fill: parent; z: 1000
        HoverHandler {
            onPointChanged: win.pointer(point.position.y)
            onHoveredChanged: if (!hovered && win.edgeMode) edgeTimer.restart()
        }
    }

    TitleBar {
        id: titleBar
        z: 10
        width: parent.width
        win: win
        title: win.title
        libraryMode: !win.inPlayer
        opacity: (win.edgeMode ? win.uiTop : win.uiShown) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        visible: opacity > 0
        menuOpen: accentPopup.visible
        onMenuClicked: accentPopup.open()
        onSidebarClicked: win.showLibrary()
        onPipClicked: win.togglePip()
    }

    LibraryView {
        id: library
        visible: !win.inPlayer
        x: 0
        y: titleBar.height
        width: parent.width
        height: parent.height - y
        playingPath: Player.path
        section: startSection
        onOpenMedia: (path, paths) => win.playMedia(path, paths)
        onAddRequested: folderDialog.open()
        onNetworkRequested: win.openDialog()
        Component.onCompleted: if (startBrowse !== "") browseTo(startBrowse)
    }

    FolderDialog {
        id: folderDialog
        title: "Ajouter un dossier à la bibliothèque"
        onAccepted: Library.addFolder(selectedFolder.toString())
    }

    // mémorise où l'on en est (pour « Continue Watching » et les barres sous les vignettes)
    Timer {
        interval: 3000
        running: win.inPlayer && Player.hasMedia && Player.playing
        repeat: true
        onTriggered: if (Settings.data.remember) Library.saveProgress(Player.path, Player.position * Player.duration, Player.duration)
    }

    // zone vidéo
    Rectangle {
        id: stage
        visible: win.inPlayer
        x: win.edgeMode ? 0 : 5 * Theme.s
        y: (win.uiShown && !win.edgeMode) ? titleBar.height : (win.edgeMode ? 0 : 5 * Theme.s)
        width: parent.width - (win.edgeMode ? 0 : 10 * Theme.s) - win.panelT * (sidePanel.width + (win.edgeMode ? 0 : 5 * Theme.s))
        height: parent.height - y - ((win.uiShown && !win.edgeMode) ? controlBar.height : (win.edgeMode ? 0 : 5 * Theme.s))
        radius: 4 * Theme.s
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
            text: "Ctrl+O pour ouvrir un fichier, ou glisse-le ici"
            color: Theme.watermark
            font.pixelSize: Theme.textPx(8)
        }

    }

    // la vidéo se déplace : plein cadre dans le lecteur, dans la carte du mini-lecteur sinon
    readonly property bool videoShown: Player.hasMedia && (win.inPlayer || mini.visible)
    readonly property real vx: win.inPlayer ? stage.x : mini.x + mini.previewX
    readonly property real vy: win.inPlayer ? stage.y : mini.y + mini.previewY
    readonly property real vw: win.inPlayer ? stage.width : mini.previewW
    readonly property real vh: win.inPlayer ? stage.height : mini.previewH

    VideoItem {
        id: video
        objectName: "video"
        z: 3
        visible: win.videoShown
        x: win.vx; y: win.vy; width: win.vw; height: win.vh
    }
    MouseArea {
        z: 4
        visible: win.videoShown
        x: win.vx; y: win.vy; width: win.vw; height: win.vh
        cursorShape: (win.fullscreen && win.curHidden) ? Qt.BlankCursor : Qt.ArrowCursor
        onClicked: { if (win.edgeMode && !win.uiBusy) { win.uiShown = false; win.uiTop = false; win.uiBottom = false }
                     win.inPlayer ? Player.toggle() : win.screen = "player" }
        onDoubleClicked: if (win.inPlayer) titleBar.toggleFullscreen()
        onWheel: (w) => { if (win.inPlayer) win.stepVolume(w.angleDelta.y > 0 ? 0.05 : -0.05) }
    }

    MiniPlayer {
        id: mini
        z: 2
        visible: !win.inPlayer && Player.hasMedia
        title: Player.title
        folderName: {
            var p = Player.path.replace(/\\/g, "/").split("/")
            return p.length > 1 ? p[p.length - 2] : ""
        }
        position: Player.position
        playing: Player.playing
        onToggle: Player.toggle()
        onCloseClicked: Player.stop()
        onDropped: win.snapMini(true)
    }
    // la miniature s'accroche au coin le plus proche (haut/bas, gauche/droite) et suit le redimensionnement
    property bool miniLeft: false
    property bool miniTop: false
    function snapMini(fromDrag) {
        if (fromDrag) {
            miniLeft = mini.x + mini.width / 2 < width / 2
            miniTop = mini.y + mini.height / 2 < (height + titleBar.height) / 2
        }
        miniAnim.to = {x: miniLeft ? 7 * Theme.s : width - mini.width - 7 * Theme.s,
                       y: miniTop ? titleBar.height + 7 * Theme.s : height - mini.height - 7 * Theme.s}
        if (fromDrag) { miniX.to = miniAnim.to.x; miniY.to = miniAnim.to.y; miniMove.restart() }
        else { mini.x = miniAnim.to.x; mini.y = miniAnim.to.y }
    }
    QtObject { id: miniAnim; property var to: ({x: 0, y: 0}) }
    ParallelAnimation {
        id: miniMove
        NumberAnimation { id: miniX; target: mini; property: "x"; duration: 200; easing.type: Easing.OutCubic }
        NumberAnimation { id: miniY; target: mini; property: "y"; duration: 200; easing.type: Easing.OutCubic }
    }
    onWidthChanged: snapMini(false)
    onHeightChanged: snapMini(false)
    Component.onCompleted: snapMini(false)

    // plein écran : fond noir derrière la colonne du panneau (même couleur que la vidéo, aucune démarcation)
    Rectangle {
        visible: win.inPlayer && win.edgeMode && win.panelT > 0.01
        color: Theme.windowBg
        x: parent.width - sidePanel.width * win.panelT
        width: sidePanel.width
        y: 0; height: parent.height
        z: 4
    }
    SidePanel {
        id: sidePanel
        tab: startPanel !== "" ? startPanel : "subs"
        visible: win.inPlayer && win.panelKind === "panel" && win.panelT > 0.01
        radius: win.edgeMode ? 0 : 4 * Theme.s
        x: parent.width - (width + (win.edgeMode ? 0 : 5 * Theme.s)) * win.panelT
        y: win.edgeMode ? titleBar.height : stage.y   // plein écran : position fixe, toujours entre les deux barres
        height: win.edgeMode ? parent.height - titleBar.height - controlBar.height : stage.height
        z: 5
    }

    QueuePanel {
        visible: win.inPlayer && win.panelKind === "queue" && win.panelT > 0.01
        radius: win.edgeMode ? 0 : 4 * Theme.s
        x: parent.width - (width + (win.edgeMode ? 0 : 5 * Theme.s)) * win.panelT
        y: win.edgeMode ? titleBar.height : stage.y   // plein écran : position fixe, toujours entre les deux barres
        height: win.edgeMode ? parent.height - titleBar.height - controlBar.height : stage.height
        z: 5
    }

    ControlBar {
        id: controlBar
        durationSec: Player.duration
        marks: win.marks
        syncOn: Settings.data.subBar === true && Player.path !== ""
        syncCues: win.barCues
        syncDelay: Player.subtitleDelay / 1000
        onDelayStep: (ms) => { Player.setSubtitleDelayMs(Player.subtitleDelay + ms); win.osd("Subtitle delay " + ((Player.subtitleDelay) / 1000).toFixed(1) + " s") }
        onCueJump: (d) => win.jumpCue(d)
        z: 10
        opacity: (win.edgeMode ? win.uiBottom : win.uiShown) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        visible: win.inPlayer && opacity > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        playing: Player.playing
        position: win.held >= 0 ? win.held : Player.position
        volume: Math.min(1, Player.volume / 2)
        timeCurrent: win.fmt((win.held >= 0 ? win.held : Player.position) * Player.duration)
        timeTotal: win.fmt(Player.duration)
        onPlayClicked: Player.toggle()
        onSeekMoved: (v) => win.seekTo(v)
        onVolumeMoved: (v) => { Player.setVolume(v * 2); win.osd("Volume " + Math.round(v * 200) + " %", v) }
        onMuteClicked: Player.toggleMute()
        onPrevClicked: Player.previous()
        onNextClicked: Player.next()
        onAudioClicked: win.openAudioMenu()
        onSubtitlesClicked: win.openSubMenu()
        onSettingsClicked: { win.showPanel = !win.showPanel; win.showQueue = false }
        onQueueClicked: { win.showQueue = !win.showQueue; win.showPanel = false }
        onSpeedClicked: win.openSpeedMenu()
        onPipClicked: win.togglePip()
        onFullscreenClicked: titleBar.toggleFullscreen()
        onBookmarkClicked: win.addBookmark()
        barItems: Settings.data.bar
    }


    // --- menus de la barre : audio, sous-titres, vitesse ---
    function fmtDelay(ms) { return (ms > 0 ? "+" : "") + (ms / 1000).toFixed(1).replace(".", ",") + " s" }
    function placeMenu(m) {
        m.x = win.width - m.width - 12 * Theme.s
        m.y = controlBar.y - m.implicitHeight - 6 * Theme.s
    }
    PopupMenu {
        id: audioMenu
        heading: "Piste audio"
        onPicked: (id) => Player.setAudioTrack(id)
        Stepper {
            label: "Décalage audio"
            valueText: win.fmtDelay(Player.audioDelay)
            onStep: (d) => Player.shiftAudioDelay(d)
        }
    }
    PopupMenu {
        id: subMenu
        heading: "Sous-titres"
        onPicked: (id) => Player.setSubtitleTrack(id)
        Rectangle {
            width: parent.width; height: 17 * Theme.s; radius: 3 * Theme.s
            color: addArea.containsMouse ? Theme.popupHover : "transparent"
            Text {
                x: 14 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                text: "Ajouter un fichier…"
                color: Theme.text; font.pixelSize: Theme.textPx(7.6)
            }
            MouseArea {
                id: addArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { subMenu.close(); subDialog.open() }
            }
        }
        Stepper {
            label: "Décalage"
            valueText: win.fmtDelay(Player.subtitleDelay)
            onStep: (d) => Player.shiftSubtitleDelay(d)
        }
    }
    PopupMenu {
        id: speedMenu
        heading: "Vitesse de lecture"
        onPicked: (id) => Player.setRate(id)
    }
    function openTrackMenu(menu, items) {
        menu.items = items
        menu.open()
        placeMenu(menu)
        Qt.callLater(function () { placeMenu(menu) })
        hideTimer.restart()
    }
    function openAudioMenu() { openTrackMenu(audioMenu, Player.audioTracks()) }
    function openSubMenu() {
        var t = Player.subtitleTracks()
        openTrackMenu(subMenu, t)
    }
    function openSpeedMenu() {
        var out = [], rates = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
        for (var i = 0; i < rates.length; i++)
            out.push({ id: rates[i], name: (rates[i] === 1.0 ? "Normale" : "×" + rates[i]), current: Math.abs(Player.rate - rates[i]) < 0.01 })
        openTrackMenu(speedMenu, out)
    }
    FileDialog {
        id: subDialog
        title: "Ajouter des sous-titres"
        nameFilters: ["Sous-titres (*.srt *.ass *.ssa *.sub *.vtt)", "Tous les fichiers (*)"]
        onAccepted: Player.addSubtitleFile(selectedFile.toString())
    }
    Timer {
        running: openMenu === "audio" || openMenu === "subs" || openMenu === "speed"
        interval: 3200
        onTriggered: openMenu === "audio" ? win.openAudioMenu() : (openMenu === "subs" ? win.openSubMenu() : win.openSpeedMenu())
    }

    // --- clavier ---
    Rectangle {
        visible: win.inPlayer && win.resumeAt > 0
        z: 20; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 90 * Theme.s
        width: rt.implicitWidth + 32 * Theme.s; height: 36 * Theme.s; radius: 6 * Theme.s; color: Theme.accent
        Text { id: rt; anchors.centerIn: parent; text: "Continue at " + win.fmtTime(win.resumeAt) + " ?"; color: "#0b1620"; font.pixelSize: Theme.textPx(9); font.weight: Font.Medium }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Player.seek(win.resumeAt / Player.duration); win.resumeAt = 0 } }
    }
    // message à l'écran quand on utilise un raccourci
    property string osdText: ""
    property string osdLast: ""
    property real osdBar: -1          // 0 à 1 : jauge sous le message (volume)
    function osd(t, bar) { osdText = t; osdLast = t; osdBar = (bar === undefined ? -1 : bar); osdTimer.restart() }
    function stepVolume(d) {
        var v = Math.max(0, Math.min(2, Player.volume + d))
        Player.setVolume(v)
        osd("Volume " + Math.round(v * 100) + " %", v / 2)
    }
    Timer { id: osdTimer; interval: 1200; onTriggered: win.osdText = "" }
    Rectangle {
        opacity: win.osdText !== "" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        visible: win.inPlayer && opacity > 0
        z: 20; anchors.horizontalCenter: parent.horizontalCenter; y: 70 * Theme.s
        width: Math.max(ot.implicitWidth + 28 * Theme.s, win.osdBar >= 0 ? 150 * Theme.s : 0); height: (win.osdBar >= 0 ? 46 : 34) * Theme.s; radius: 6 * Theme.s
        color: Qt.rgba(0, 0, 0, 0.72)
        Rectangle { visible: win.osdBar >= 0; x: 14 * Theme.s; y: parent.height - 12 * Theme.s; width: parent.width - 28 * Theme.s; height: 4 * Theme.s; radius: 2 * Theme.s; color: "#33ffffff"
                    Rectangle { width: parent.width * Math.max(0, Math.min(1, win.osdBar)); height: parent.height; radius: 2 * Theme.s; color: win.osdBar > 0.5 ? "#e8a13a" : Theme.accent } }
        Text { id: ot; anchors.horizontalCenter: parent.horizontalCenter; y: 8 * Theme.s; text: win.osdLast; color: "white"; font.pixelSize: Theme.textPx(9.5) }
    }
    Shortcut { sequence: "Space"; enabled: win.inPlayer; onActivated: { Player.toggle(); win.osd(Player.playing ? "Play" : "Pause") } }
    Shortcut { sequence: "F"; onActivated: titleBar.toggleFullscreen() }
    Shortcut { sequence: "Escape"; enabled: win.fullscreen; onActivated: win.showNormal() }
    Shortcut { sequence: "Ctrl+O"; onActivated: win.openFile() }
    Shortcut { sequence: "Ctrl+U"; onActivated: win.openDialog() }
    Shortcut { sequence: "Left"; onActivated: { Player.seekBy(-5000); win.osd("−5 s") } }
    Shortcut { sequence: "Right"; onActivated: { Player.seekBy(5000); win.osd("+5 s") } }
    Shortcut { sequence: "Up"; onActivated: win.stepVolume(0.05) }
    Shortcut { sequence: "Down"; onActivated: win.stepVolume(-0.05) }
    // raccourcis compatibles VLC (pour ceux qui en viennent)
    Shortcut { sequence: "N"; enabled: win.inPlayer; onActivated: { Player.next(); win.osd("Next") } }
    Shortcut { sequence: "P"; enabled: win.inPlayer; onActivated: { Player.previous(); win.osd("Previous") } }
    Shortcut { sequence: "S"; enabled: win.inPlayer; onActivated: Player.stop() }
    Shortcut { sequence: "T"; enabled: win.inPlayer; onActivated: win.osd(win.fmtTime(Player.position * Player.duration) + " / " + win.fmtTime(Player.duration)) }
    Shortcut { sequence: "E"; enabled: win.inPlayer; onActivated: win.osd(Player.nextFrame()) }
    Shortcut { sequence: "Shift+Left"; enabled: win.inPlayer; onActivated: { Player.seekBy(-3000); win.osd("−3 s") } }
    Shortcut { sequence: "Shift+Right"; enabled: win.inPlayer; onActivated: { Player.seekBy(3000); win.osd("+3 s") } }
    Shortcut { sequence: "Alt+Left"; enabled: win.inPlayer; onActivated: { Player.seekBy(-10000); win.osd("−10 s") } }
    Shortcut { sequence: "Alt+Right"; enabled: win.inPlayer; onActivated: { Player.seekBy(10000); win.osd("+10 s") } }
    Shortcut { sequence: "Ctrl+Left"; enabled: win.inPlayer; onActivated: { Player.seekBy(-60000); win.osd("−1 min") } }
    Shortcut { sequence: "Ctrl+Right"; enabled: win.inPlayer; onActivated: { Player.seekBy(60000); win.osd("+1 min") } }
    Shortcut { sequence: "V"; enabled: win.inPlayer; onActivated: win.osd("Subtitles: " + Player.cycleTrack("subs")) }
    Shortcut { sequence: "B"; enabled: win.inPlayer; onActivated: win.osd("Audio: " + Player.cycleTrack("audio")) }
    Shortcut { sequence: "G"; enabled: win.inPlayer; onActivated: { Player.setSubtitleDelayMs(Player.subtitleDelay - 50); win.osd("Subtitle delay " + (Player.subtitleDelay / 1000).toFixed(2) + " s") } }
    Shortcut { sequence: "H"; enabled: win.inPlayer; onActivated: { Player.setSubtitleDelayMs(Player.subtitleDelay + 50); win.osd("Subtitle delay " + (Player.subtitleDelay / 1000).toFixed(2) + " s") } }
    Shortcut { sequence: "J"; enabled: win.inPlayer; onActivated: { Player.setAudioDelayMs(Player.audioDelay - 50); win.osd("Audio delay " + (Player.audioDelay / 1000).toFixed(2) + " s") } }
    Shortcut { sequence: "K"; enabled: win.inPlayer; onActivated: { Player.setAudioDelayMs(Player.audioDelay + 50); win.osd("Audio delay " + (Player.audioDelay / 1000).toFixed(2) + " s") } }
    Shortcut { sequence: "A"; enabled: win.inPlayer; onActivated: { var o = ["", "16:9", "4:3", "1:1", "21:9"], i = o.indexOf(Settings.data.aspect); var n = o[(i + 1) % o.length]; Settings.set("aspect", n); win.osd("Aspect ratio: " + (n === "" ? "Original" : n)) } }
    Shortcut { sequence: "+"; enabled: win.inPlayer; onActivated: win.stepRate(1) }
    Shortcut { sequence: "="; enabled: win.inPlayer; onActivated: { Player.setRate(1.0); win.osd("Speed 1×") } }
    Shortcut { sequence: "-"; enabled: win.inPlayer; onActivated: win.stepRate(-1) }
    function stepRate(d) {
        var r = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 4.0], i = 3, best = 99
        for (var k = 0; k < r.length; k++) if (Math.abs(r[k] - Player.rate) < best) { best = Math.abs(r[k] - Player.rate); i = k }
        var n = r[Math.max(0, Math.min(r.length - 1, i + d))]
        Player.setRate(n); osd("Speed " + n + "×")
    }
    Shortcut { sequence: "Q"; enabled: win.inPlayer; onActivated: { win.showQueue = !win.showQueue; win.showPanel = false } }
    Shortcut { sequence: "Ctrl+B"; enabled: win.inPlayer; onActivated: win.addBookmark() }
    Shortcut { sequence: "M"; onActivated: { Player.toggleMute(); win.osd("Mute") } }
    Shortcut { sequence: "L"; onActivated: Settings.set("theme", Theme.light ? "dark" : "light") }

    FileDialog {
        id: fileDialog
        title: "Ouvrir une vidéo"
        nameFilters: ["Vidéos et musique (*.mp4 *.mkv *.avi *.mov *.webm *.wmv *.flv *.m4v *.ts *.mp3 *.flac *.ogg *.wav *.m4a *.aac)", "Tous les fichiers (*)"]
        onAccepted: win.playMedia(selectedFile.toString())
    }

    OpenDialog {
        id: openDlg
        onOpenFile: win.openFile()
        onOpenUrl: (u) => win.playMedia(u)
        onOpenList: listDialog.open()
    }
    FileDialog {
        id: listDialog
        title: "Ouvrir une liste de lecture"
        nameFilters: ["Listes (*.m3u *.m3u8)"]
        onAccepted: { if (Player.loadM3u(selectedFile.toString()) > 0) { win.screen = "player"; win.poke() } }
    }

    DropArea {
        anchors.fill: parent
        onDropped: (d) => { if (d.hasUrls) win.playMedia(d.urls[0].toString()) }
    }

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

    // réglages rapides (les vrais réglages viennent en phase 6)
    Popup {
        id: accentPopup
        x: 33 * Theme.s
        y: titleBar.height
        padding: 12 * Theme.s
        background: Rectangle {
            color: "#232323"
            border.color: "#343434"
            radius: 6
        }
        contentItem: Column {
            spacing: 10
            Text {
                text: "Couleur d'accent"
                color: "#999999"
                font.pixelSize: Theme.textPx(7.6)
            }
            Row {
                spacing: 9
                Repeater {
                    model: Theme.accents
                    delegate: Rectangle {
                        width: 18; height: 18; radius: 9
                        color: modelData.value
                        border.width: Qt.colorEqual(Theme.accent, modelData.value) ? 2 : 0
                        border.color: "#e8e8e8"
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Settings.set("accent", modelData.value.toString())
                        }
                    }
                }
            }
            Text {
                text: Theme.light ? "Thème : clair (L)" : "Thème : sombre (L)"
                color: "#999999"
                font.pixelSize: Theme.textPx(7.6)
                MouseArea { anchors.fill: parent; onClicked: Settings.set("theme", Theme.light ? "dark" : "light") }
            }
            Text {
                text: "Ouvrir un flux ou une liste… (Ctrl+U)"
                color: "#999999"
                font.pixelSize: Theme.textPx(7.6)
                MouseArea { anchors.fill: parent; onClicked: { accentPopup.close(); win.openDialog() } }
            }
            Text {
                text: "Ouvrir un fichier… (Ctrl+O)"
                color: "#999999"
                font.pixelSize: Theme.textPx(7.6)
                MouseArea { anchors.fill: parent; onClicked: { accentPopup.close(); win.openFile() } }
            }
            Text {
                text: "Réglages…"
                color: "#999999"
                font.pixelSize: Theme.textPx(7.6)
                MouseArea { anchors.fill: parent; onClicked: { accentPopup.close(); win.showSettings = true } }
            }
        }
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
        anchors.topMargin: titleBar.height
        visible: win.showOnboarding
        step: forceOnboarding > 0 ? forceOnboarding : 0
        onFinished: win.showOnboarding = false
    }
    SettingsDialog {
        id: settingsDialog
        anchors.fill: parent
        visible: win.showSettings
        page: startSettings !== "" ? startSettings : "general"
        onClosed: win.showSettings = false
    }
}
