import QtQuick
import QtQuick.Window
import QtQuick.Controls.Basic
import PylonUI

Window {
    id: win
    width: Math.round(1122 * Theme.s)
    height: Math.round(634 * Theme.s)
    minimumWidth: 720
    minimumHeight: 420
    visible: true
    color: Theme.windowBg
    title: "Pylon"
    flags: Qt.Window | Qt.FramelessWindowHint

    // état de démonstration (la vraie lecture arrive en phase 3)
    property bool playing: false
    property real position: 130 / (25 * 60 + 40)   // 00:02:10 sur 00:25:40, comme le design
    property real volume: 0.35
    readonly property real duration: 25 * 60 + 40

    function fmt(sec) {
        var s = Math.floor(sec)
        var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60
        function two(n) { return (n < 10 ? "0" : "") + n }
        return two(h) + ":" + two(m) + ":" + two(r)
    }

    TitleBar {
        id: titleBar
        width: parent.width
        win: win
        menuOpen: accentPopup.visible
        onMenuClicked: accentPopup.open()
    }

    // zone vidéo (espace réservé : la vidéo arrive en phase 3)
    Rectangle {
        id: stage
        x: 5 * Theme.s
        y: titleBar.height
        width: parent.width - 10 * Theme.s
        height: parent.height - titleBar.height - controlBar.height
        radius: 4 * Theme.s
        color: Theme.stageBg
        clip: true

        Rectangle {
            id: ground
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: parent.height * 0.244
            radius: stage.radius
            color: Theme.ground
        }
        Rectangle {
            anchors.left: ground.left
            anchors.right: ground.right
            anchors.top: ground.top
            height: stage.radius * 2
            color: Theme.ground
        }
        Icon {
            anchors.centerIn: parent
            vw: 120; vh: 120
            strokePath: Glyphs.pylon
            strokeWidth: 8
            color: Theme.watermark
        }
    }

    ControlBar {
        id: controlBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        playing: win.playing
        position: win.position
        volume: win.volume
        timeCurrent: win.fmt(win.position * win.duration)
        timeTotal: win.fmt(win.duration)
        onPlayClicked: win.playing = !win.playing
        onSeekMoved: (v) => win.position = v
        onVolumeMoved: (v) => win.volume = v
        onMuteClicked: win.volume = win.volume > 0 ? 0 : 0.35
    }

    // outil de vérification : capture de la fenêtre (lancé avec --shot)
    Timer {
        running: shotPath !== ""
        interval: 1500
        onTriggered: win.contentItem.grabToImage(function (r) {
            r.saveToFile(shotPath)
            console.log("capture: " + shotPath + " " + win.width + "x" + win.height)
            Qt.quit()
        })
    }

    Shortcut { sequence: "Space"; onActivated: win.playing = !win.playing }
    Shortcut { sequence: "F"; onActivated: titleBar.toggleFullscreen() }

    // choix de la couleur d'accent (aperçu : les réglages complets viennent en phase 6)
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
                color: Theme.text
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
