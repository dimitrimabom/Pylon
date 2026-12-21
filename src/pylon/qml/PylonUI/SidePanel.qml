import QtQuick
import Pylon

// Panneau latéral droit du lecteur : 4 onglets (Sous-titres, Audio, Vidéo, Lecture).
Rectangle {
    id: root
    property string tab: "subs"
    property var cues: []
    property var subTracks: []
    property var audTracks: []
    property int sleepChoice: 0
    property real sleepLeft: 0          // secondes restantes du minuteur de veille (0 = inactif)
    readonly property real nowSec: Player.position * Player.duration

    color: Theme.windowBg
    width: 238 * Theme.s
    clip: true

    function reload() { cues = Player.subtitleCues(); subTracks = Player.subtitleTracks(); audTracks = Player.audioTracks() }
    readonly property string curPath: Player.path
    onCurPathChanged: reload()
    onVisibleChanged: if (visible) reload()
    Timer { interval: 1500; repeat: true; running: root.visible; onTriggered: { root.subTracks = Player.subtitleTracks(); root.audTracks = Player.audioTracks() } }
    Timer {
        interval: 1000; repeat: true; running: root.sleepLeft > 0
        onTriggered: { root.sleepLeft -= 1; if (root.sleepLeft <= 0) { root.sleepLeft = 0; if (Player.playing) Player.toggle() } }
    }

    // ---- composants ----
    component Head: Text { color: Theme.libBright; font.pixelSize: Theme.textPx(8.6); font.weight: Font.Medium }
    component Label: Text { color: Theme.textDim; font.pixelSize: Theme.textPx(7.8) }
    component Chip: Rectangle {
        property string label
        property bool on: false
        signal clicked
        implicitWidth: t.implicitWidth + 14 * Theme.s; implicitHeight: 20 * Theme.s; radius: 3 * Theme.s
        color: on ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : (ma.containsMouse ? Theme.popupHover : Theme.track)
        Text { id: t; anchors.centerIn: parent; text: parent.label; color: parent.on ? Theme.accent : Theme.text; font.pixelSize: Theme.textPx(7.6) }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }
    // curseur : valeur en ms (de min à max), pas de 100 ms
    component Slide: Item {
        id: sl
        property int value: 0
        property int from: -5000
        property int to: 5000
        signal moved(int v)
        height: 24 * Theme.s
        Rectangle { y: 9 * Theme.s; width: parent.width; height: 7 * Theme.s; radius: 3 * Theme.s; color: Theme.track }
        Rectangle { x: parent.width / 2; y: 9 * Theme.s; width: (sl.value / (sl.to - sl.from)) * parent.width; height: 7 * Theme.s; color: Theme.trackFill }
        Rectangle { x: (sl.value - sl.from) / (sl.to - sl.from) * (parent.width - width); y: 4 * Theme.s; width: 5 * Theme.s; height: 17 * Theme.s; radius: 2 * Theme.s; color: Theme.accent }
        MouseArea {
            anchors.fill: parent
            function set(x) { var f = Math.max(0, Math.min(1, x / width)); sl.moved(Math.round((sl.from + f * (sl.to - sl.from)) / 100) * 100) }
            onPressed: (m) => set(m.x)
            onPositionChanged: (m) => set(m.x)
        }
    }
    component Row2: Item {
        property string label
        property string value
        height: 16 * Theme.s
        Label { text: parent.label; anchors.verticalCenter: parent.verticalCenter }
        Text { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: parent.value; color: Theme.libBright; font.pixelSize: Theme.textPx(7.8) }
    }
    component TrackList: Column {
        property var tracks: []
        signal picked(int id)
        spacing: 2 * Theme.s
        Repeater {
            model: parent.tracks
            Rectangle {
                width: parent.width; height: 22 * Theme.s; radius: 3 * Theme.s
                color: modelData.current ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : (tm.containsMouse ? Theme.popupHover : "transparent")
                Text { x: 8 * Theme.s; width: parent.width - 16 * Theme.s; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter
                       text: modelData.name; color: modelData.current ? Theme.accent : Theme.text; font.pixelSize: Theme.textPx(7.8) }
                MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.parent.picked(modelData.id) }
            }
        }
    }

    // ---- onglets ----
    Row {
        id: tabs
        x: 6 * Theme.s; y: 6 * Theme.s; width: parent.width - 12 * Theme.s; spacing: 2 * Theme.s
        Repeater {
            model: [{ id: "subs", n: "Subtitles" }, { id: "audio", n: "Audio" }, { id: "video", n: "Video" }, { id: "play", n: "Playback" }]
            Rectangle {
                width: (tabs.width - 6 * Theme.s) / 4; height: 24 * Theme.s; radius: 3 * Theme.s
                color: root.tab === modelData.id ? Theme.popupHover : "transparent"
                Text { anchors.centerIn: parent; text: modelData.n; font.pixelSize: Theme.textPx(7.4)
                       color: root.tab === modelData.id ? Theme.accent : Theme.textDim }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.tab = modelData.id }
            }
        }
    }
    Rectangle { y: tabs.y + tabs.height + 4 * Theme.s; width: parent.width; height: 1; color: Theme.divider }

    Flickable {
        x: 0; y: 38 * Theme.s; width: parent.width; height: parent.height - y
        contentHeight: body.height + 20 * Theme.s; clip: true

        Item {
            id: body
            x: 10 * Theme.s; width: parent.width - 20 * Theme.s
            height: Math.max(subsCol.height, audCol.height, vidCol.height, playCol.height)

            // ===== Sous-titres =====
            Column {
                id: subsCol; visible: root.tab === "subs"; width: parent.width; spacing: 8 * Theme.s; topPadding: 4 * Theme.s
                Head { text: "Timing" }
                Row2 { width: parent.width; label: "Delay"; value: (Player.subtitleDelay / 1000).toFixed(1) + " s" }
                Slide { width: parent.width; value: Player.subtitleDelay; onMoved: (v) => Player.setSubtitleDelayMs(v) }
                Row {
                    spacing: 5 * Theme.s
                    Chip { label: "Reset"; onClicked: Player.setSubtitleDelayMs(0) }
                    Chip {
                        label: "Sync next line to now"
                        onClicked: {
                            for (var i = 0; i < root.cues.length; i++)
                                if (root.cues[i][0] + Player.subtitleDelay / 1000 >= root.nowSec - 0.5) {
                                    Player.setSubtitleDelayMs(Math.max(-60000, Math.min(60000, Math.round((root.nowSec - root.cues[i][0]) * 10) * 100)))
                                    break
                                }
                        }
                    }
                }

                Head { text: "Timeline" }
                Rectangle {
                    id: tl
                    width: parent.width; height: 40 * Theme.s; radius: 3 * Theme.s; color: Theme.track; clip: true
                    readonly property real span: 30    // secondes affichées de chaque côté
                    Repeater {
                        model: root.cues
                        Rectangle {
                            readonly property real a: modelData[0] + Player.subtitleDelay / 1000
                            readonly property real b: modelData[1] + Player.subtitleDelay / 1000
                            visible: b > root.nowSec - tl.span && a < root.nowSec + tl.span
                            x: (a - root.nowSec + tl.span) / (2 * tl.span) * tl.width
                            width: Math.max(2, (b - a) / (2 * tl.span) * tl.width)
                            y: 8 * Theme.s; height: tl.height - 16 * Theme.s; radius: 2 * Theme.s
                            color: (a <= root.nowSec && root.nowSec <= b) ? Theme.accent : Theme.trackFill
                        }
                    }
                    Rectangle { x: tl.width / 2 - 1; width: 2; height: tl.height; color: Theme.libBright }
                    Text { visible: root.cues.length === 0; anchors.centerIn: parent; text: "No subtitle file found"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.4) }
                    MouseArea {
                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                        onClicked: (m) => { var t = root.nowSec + (m.x / width * 2 - 1) * tl.span; Player.seek(Math.max(0, t) / Player.duration) }
                    }
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap; color: Theme.libBright; font.pixelSize: Theme.textPx(7.8)
                    text: { for (var i = 0; i < root.cues.length; i++) if (root.cues[i][0] + Player.subtitleDelay / 1000 <= root.nowSec && root.nowSec <= root.cues[i][1] + Player.subtitleDelay / 1000) return root.cues[i][2]; return "" }
                }

                Head { text: "Track" }
                TrackList { width: parent.width; tracks: root.subTracks; onPicked: (id) => { Player.setSubtitleTrack(id); root.subTracks = Player.subtitleTracks() } }

                Head { text: "Style" }
                Label { width: parent.width; wrapMode: Text.WordWrap; text: "Applies at next launch" }
                Row {
                    spacing: 4 * Theme.s
                    Repeater {
                        model: [["#FFFFFF", "White"], ["#FFFF00", "Yellow"], ["#00FFFF", "Cyan"], ["#00FF00", "Green"]]
                        Chip { label: modelData[1]; on: Settings.data.subColor === modelData[0]; onClicked: Settings.set("subColor", modelData[0]) }
                    }
                }
                Row {
                    spacing: 4 * Theme.s
                    Repeater {
                        model: [[20, "Small"], [16, "Normal"], [12, "Large"], [9, "Larger"]]
                        Chip { label: modelData[1]; on: Settings.data.subSize === modelData[0]; onClicked: Settings.set("subSize", modelData[0]) }
                    }
                    Chip { label: "Bold"; on: Settings.data.subBold === true; onClicked: Settings.set("subBold", !(Settings.data.subBold === true)) }
                }
            }

            // ===== Audio =====
            Column {
                id: audCol; visible: root.tab === "audio"; width: parent.width; spacing: 8 * Theme.s; topPadding: 4 * Theme.s
                Head { text: "Timing" }
                Row2 { width: parent.width; label: "Delay"; value: (Player.audioDelay / 1000).toFixed(1) + " s" }
                Slide { width: parent.width; value: Player.audioDelay; onMoved: (v) => Player.setAudioDelayMs(v) }
                Chip { label: "Reset"; onClicked: Player.setAudioDelayMs(0) }
                Head { text: "Track" }
                TrackList { width: parent.width; tracks: root.audTracks; onPicked: (id) => { Player.setAudioTrack(id); root.audTracks = Player.audioTracks() } }
            }

            // ===== Vidéo =====
            Column {
                id: vidCol; visible: root.tab === "video"; width: parent.width; spacing: 8 * Theme.s; topPadding: 4 * Theme.s
                Head { text: "Filters" }
                Label { width: parent.width; wrapMode: Text.WordWrap; text: "Flip, rotate, zoom, HDR and aspect ratio are coming in a later version." }
            }

            // ===== Lecture =====
            Column {
                id: playCol; visible: root.tab === "play"; width: parent.width; spacing: 8 * Theme.s; topPadding: 4 * Theme.s
                Head { text: "Bookmarks" }
                Chip { label: "Add at current time (Ctrl+B)"; onClicked: win.addBookmark() }
                Repeater {
                    model: win.marks
                    Rectangle {
                        width: playCol.width; height: 22 * Theme.s; radius: 3 * Theme.s
                        color: bm.containsMouse ? Theme.popupHover : "transparent"
                        Text { x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: win.fmtTime(modelData[1]); color: Theme.text; font.pixelSize: Theme.textPx(7.8) }
                        Text { anchors.right: parent.right; anchors.rightMargin: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "✕"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.8)
                               MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: win.removeBookmark(modelData[0]) } }
                        MouseArea { id: bm; anchors.fill: parent; anchors.rightMargin: 24 * Theme.s; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Player.seek(modelData[1] / Player.duration) }
                    }
                }
                Head { text: "Speed" }
                Flow {
                    width: parent.width; spacing: 4 * Theme.s
                    Repeater {
                        model: [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]
                        Chip { label: modelData + "×"; on: Math.abs(Player.rate - modelData) < 0.01; onClicked: Player.setRate(modelData) }
                    }
                }
                Head { text: "Sleep timer" }
                Flow {
                    width: parent.width; spacing: 4 * Theme.s
                    Repeater {
                        model: [[0, "Off"], [15, "15 min"], [30, "30 min"], [60, "60 min"]]
                        Chip { label: modelData[1]; on: root.sleepChoice === modelData[0]
                               onClicked: { root.sleepChoice = modelData[0]; root.sleepLeft = modelData[0] * 60 } }
                    }
                }
                Label { visible: root.sleepLeft > 0; text: "Pauses in " + Math.ceil(root.sleepLeft / 60) + " min" }
            }
        }
    }
}
