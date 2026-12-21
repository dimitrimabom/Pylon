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
    color: Theme.windowBg
    title: player.hasMedia ? player.title : "Pylon"
    flags: Qt.Window | Qt.FramelessWindowHint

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
    function seekTo(v) {
        held = v
        holdTimer.restart()
        player.seek(v)
    }
    function openFile() { fileDialog.open() }

    Timer {
        id: hideTimer
        interval: 2500
        onTriggered: if (win.fullscreen && player.playing && !accentPopup.visible) win.uiShown = false
    }
    Timer { id: holdTimer; interval: 600; onTriggered: win.held = -1 }
    onFullscreenChanged: poke()

    Item {
        anchors.fill: parent
        HoverHandler { onPointChanged: win.poke() }
    }

    TitleBar {
        id: titleBar
        width: parent.width
        win: win
        title: win.title
        visible: win.uiShown
        menuOpen: accentPopup.visible
        onMenuClicked: accentPopup.open()
        onSidebarClicked: win.openFile()
    }

    // zone vidéo
    Rectangle {
        id: stage
        x: 5 * Theme.s
        y: win.uiShown ? titleBar.height : 5 * Theme.s
        width: parent.width - 10 * Theme.s
        height: parent.height - y - (win.uiShown ? controlBar.height : 5 * Theme.s)
        radius: 4 * Theme.s
        color: Theme.stageBg
        clip: true

        Rectangle {
            visible: !player.hasMedia
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: parent.height * 0.244
            color: Theme.ground
        }
        Icon {
            visible: !player.hasMedia
            anchors.centerIn: parent
            vw: 120; vh: 120
            strokePath: Glyphs.pylon
            strokeWidth: 8
            color: Theme.watermark
        }
        Text {
            visible: !player.hasMedia
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.08
            text: "Ctrl+O pour ouvrir un fichier, ou glisse-le ici"
            color: Theme.watermark
            font.pixelSize: Theme.textPx(8)
        }

        VideoItem {
            id: video
            objectName: "video"
            anchors.fill: parent
            visible: player.hasMedia
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: (win.fullscreen && !win.uiShown) ? Qt.BlankCursor : Qt.ArrowCursor
            onClicked: player.hasMedia ? player.toggle() : win.openFile()
            onDoubleClicked: titleBar.toggleFullscreen()
        }
    }

    ControlBar {
        id: controlBar
        visible: win.uiShown
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        playing: player.playing
        position: win.held >= 0 ? win.held : player.position
        volume: player.volume
        timeCurrent: win.fmt((win.held >= 0 ? win.held : player.position) * player.duration)
        timeTotal: win.fmt(player.duration)
        onPlayClicked: player.toggle()
        onSeekMoved: (v) => win.seekTo(v)
        onVolumeMoved: (v) => player.setVolume(v)
        onMuteClicked: player.toggleMute()
        onPrevClicked: player.seekBy(-10000)
        onNextClicked: player.seekBy(10000)
    }

    // --- clavier ---
    Shortcut { sequence: "Space"; onActivated: player.toggle() }
    Shortcut { sequence: "F"; onActivated: titleBar.toggleFullscreen() }
    Shortcut { sequence: "Escape"; enabled: win.fullscreen; onActivated: win.showNormal() }
    Shortcut { sequence: "Ctrl+O"; onActivated: win.openFile() }
    Shortcut { sequence: "Left"; onActivated: player.seekBy(-5000) }
    Shortcut { sequence: "Right"; onActivated: player.seekBy(5000) }
    Shortcut { sequence: "Up"; onActivated: player.setVolume(Math.min(1, player.volume + 0.05)) }
    Shortcut { sequence: "Down"; onActivated: player.setVolume(Math.max(0, player.volume - 0.05)) }
    Shortcut { sequence: "M"; onActivated: player.toggleMute() }
    Shortcut { sequence: "L"; onActivated: Theme.light = !Theme.light }

    FileDialog {
        id: fileDialog
        title: "Ouvrir une vidéo"
        nameFilters: ["Vidéos et musique (*.mp4 *.mkv *.avi *.mov *.webm *.wmv *.flv *.m4v *.ts *.mp3 *.flac *.ogg *.wav *.m4a *.aac)", "Tous les fichiers (*)"]
        onAccepted: player.open(selectedFile.toString())
    }

    DropArea {
        anchors.fill: parent
        onDropped: (d) => { if (d.hasUrls) player.open(d.urls[0].toString()) }
    }

    // outil de vérification : capture de la fenêtre (lancé avec --shot)
    Timer {
        running: shotPath !== ""
        interval: shotDelay
        onTriggered: win.contentItem.grabToImage(function (r) {
            r.saveToFile(shotPath)
            console.log("capture: " + shotPath + " " + win.width + "x" + win.height
                        + " etat=" + player.state + " pos=" + player.position.toFixed(3)
                        + " duree=" + player.duration.toFixed(1) + " images=" + video.frames)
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
                            onClicked: Theme.accent = modelData.value
                        }
                    }
                }
            }
            Text {
                text: Theme.light ? "Thème : clair (L)" : "Thème : sombre (L)"
                color: "#999999"
                font.pixelSize: Theme.textPx(7.6)
                MouseArea { anchors.fill: parent; onClicked: Theme.light = !Theme.light }
            }
            Text {
                text: "Ouvrir un fichier… (Ctrl+O)"
                color: "#999999"
                font.pixelSize: Theme.textPx(7.6)
                MouseArea { anchors.fill: parent; onClicked: { accentPopup.close(); win.openFile() } }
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
}
