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

    // ---- style des sous-titres : réglages + préréglages (appliqués après une courte pause) ----
    readonly property var styleKeys: ["subFont", "subColor", "subOutlineColor", "subOutline", "subBg", "subOffset", "subSize", "subBold"]
    readonly property var builtinPresets: ({
        "Default": { subFont: "", subColor: "#FFFFFF", subOutlineColor: "#000000", subOutline: 4, subBg: 0, subOffset: 0, subSize: 16, subBold: false },
        "Anime": { subFont: "", subColor: "#FFFF00", subOutlineColor: "#000000", subOutline: 6, subBg: 0, subOffset: 0, subSize: 14, subBold: true },
        "Loud and then quiet movies": { subFont: "", subColor: "#FFFFFF", subOutlineColor: "#000000", subOutline: 2, subBg: 55, subOffset: 20, subSize: 18, subBold: false }
    })
    property bool presetsOpen: false
    function presetNames() {
        var n = Object.keys(builtinPresets), u = Object.keys(Settings.data.subPresets || {})
        return n.concat(u)
    }
    function presetData(name) { return builtinPresets[name] || (Settings.data.subPresets || {})[name] }
    function styleSet(k, v) { Settings.set(k, v); styleTimer.restart() }
    function applyPreset(name) {
        var d = presetData(name); if (!d) return
        for (var i = 0; i < styleKeys.length; i++) Settings.set(styleKeys[i], d[styleKeys[i]])
        Settings.set("subPreset", name); presetsOpen = false; styleTimer.restart()
    }
    function newPreset() {
        var all = Object.assign({}, Settings.data.subPresets || {}), n = 1
        while (all["Custom Preset 0" + n] !== undefined) n++
        var name = "Custom Preset 0" + n, d = {}
        for (var i = 0; i < styleKeys.length; i++) d[styleKeys[i]] = Settings.data[styleKeys[i]]
        all[name] = d
        Settings.set("subPresets", all); Settings.set("subPreset", name); presetsOpen = false
    }
    function deletePreset(name) {
        var all = Object.assign({}, Settings.data.subPresets || {}); delete all[name]
        Settings.set("subPresets", all); if (Settings.data.subPreset === name) Settings.set("subPreset", "Default")
    }
    Timer { id: styleTimer; interval: 700; onTriggered: Player.restyle() }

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
    // curseur générique : valeur de from à to
    component Fader: Item {
        id: fd
        property real value: 0
        property real from: 0
        property real to: 1
        signal moved(real v)
        height: 22 * Theme.s
        Rectangle { y: 8 * Theme.s; width: parent.width; height: 6 * Theme.s; radius: 3 * Theme.s; color: Theme.track }
        Rectangle { y: 8 * Theme.s; width: (fd.value - fd.from) / (fd.to - fd.from) * parent.width; height: 6 * Theme.s; radius: 3 * Theme.s; color: Theme.trackFill }
        Rectangle { x: (fd.value - fd.from) / (fd.to - fd.from) * (parent.width - width); y: 3 * Theme.s; width: 5 * Theme.s; height: 16 * Theme.s; radius: 2 * Theme.s; color: Theme.accent }
        MouseArea {
            anchors.fill: parent
            function set(x) { fd.moved(fd.from + Math.max(0, Math.min(1, x / width)) * (fd.to - fd.from)) }
            onPressed: (m) => set(m.x)
            onPositionChanged: (m) => set(m.x)
        }
    }
    // champ texte (police, couleur hexadécimale)
    component Field: Rectangle {
        id: fld
        property string text
        property bool swatch: false
        signal edited(string v)
        height: 24 * Theme.s; radius: 3 * Theme.s; color: Theme.track
        border.width: ti.activeFocus ? 1 : 0; border.color: Theme.accent
        TextInput {
            id: ti
            x: 8 * Theme.s; width: parent.width - 16 * Theme.s - (fld.swatch ? 22 * Theme.s : 0); anchors.verticalCenter: parent.verticalCenter
            text: fld.text; color: Theme.text; font.pixelSize: Theme.textPx(7.8); clip: true; selectByMouse: true
            onEditingFinished: fld.edited(text)
        }
        Rectangle { visible: fld.swatch; anchors.right: parent.right; anchors.rightMargin: 6 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                    width: 13 * Theme.s; height: 13 * Theme.s; radius: 2 * Theme.s; color: fld.text; border.width: 1; border.color: Theme.divider }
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

                Chip { label: "Show timeline on the progress bar"; on: Settings.data.subBar === true; onClicked: Settings.set("subBar", !(Settings.data.subBar === true)) }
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

                Head { text: "Appearance" }
                // préréglages
                Rectangle {
                    width: parent.width; height: 26 * Theme.s; radius: 3 * Theme.s; color: pm.containsMouse ? Theme.popupHover : Theme.track
                    Text { x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "Preset: " + Settings.data.subPreset; color: Theme.text; font.pixelSize: Theme.textPx(7.8) }
                    Text { anchors.right: parent.right; anchors.rightMargin: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: root.presetsOpen ? "▴" : "▾"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.8) }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.presetsOpen = !root.presetsOpen }
                }
                Column {
                    visible: root.presetsOpen; width: parent.width; spacing: 1
                    Rectangle {
                        width: parent.width; height: 22 * Theme.s; radius: 3 * Theme.s; color: np.containsMouse ? Theme.popupHover : "transparent"
                        Text { x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "+  New Custom Preset"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.8) }
                        MouseArea { id: np; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.newPreset() }
                    }
                    Repeater {
                        model: root.presetNames()
                        Rectangle {
                            width: subsCol.width; height: 22 * Theme.s; radius: 3 * Theme.s; color: pr.containsMouse ? Theme.popupHover : "transparent"
                            readonly property bool mine: root.builtinPresets[modelData] === undefined
                            Text { x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: modelData; color: Theme.text; font.pixelSize: Theme.textPx(7.8) }
                            Text { visible: Settings.data.subPreset === modelData; anchors.right: parent.right; anchors.rightMargin: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "✓"; color: Theme.accent; font.pixelSize: Theme.textPx(8) }
                            Text { visible: parent.mine && pr.containsMouse; anchors.right: parent.right; anchors.rightMargin: 26 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "✕"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.8)
                                   MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.deletePreset(modelData) } }
                            MouseArea { id: pr; anchors.fill: parent; anchors.rightMargin: 40 * Theme.s; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.applyPreset(modelData) }
                        }
                    }
                }
                Label { text: "Subtitle font" }
                Field { width: parent.width; text: Settings.data.subFont === "" ? "Default" : Settings.data.subFont
                        onEdited: (v) => root.styleSet("subFont", v === "Default" ? "" : v) }
                Label { text: "Text color" }
                Field { width: parent.width; swatch: true; text: Settings.data.subColor; onEdited: (v) => root.styleSet("subColor", v) }
                Label { text: "Outline color" }
                Field { width: parent.width; swatch: true; text: Settings.data.subOutlineColor; onEdited: (v) => root.styleSet("subOutlineColor", v) }
                Row2 { width: parent.width; label: "Subtitle offset"; value: Settings.data.subOffset + " px" }
                Fader { width: parent.width; from: 0; to: 200; value: Settings.data.subOffset; onMoved: (v) => root.styleSet("subOffset", Math.round(v / 5) * 5) }
                Row2 { width: parent.width; label: "Font size"; value: Math.round(1600 / Settings.data.subSize) + " %" }
                Fader { width: parent.width; from: 8; to: 24; value: 32 - Settings.data.subSize; onMoved: (v) => root.styleSet("subSize", Math.round(32 - v)) }
                Row2 { width: parent.width; label: "Outline thickness"; value: ["None", "Thin", "Normal", "Thick"][Math.round(Settings.data.subOutline / 2)] }
                Fader { width: parent.width; from: 0; to: 6; value: Settings.data.subOutline; onMoved: (v) => root.styleSet("subOutline", Math.round(v / 2) * 2) }
                Row2 { width: parent.width; label: "Background opacity"; value: Settings.data.subBg + " %" }
                Fader { width: parent.width; from: 0; to: 100; value: Settings.data.subBg; onMoved: (v) => root.styleSet("subBg", Math.round(v / 5) * 5) }
                Chip { label: "Bold"; on: Settings.data.subBold === true; onClicked: root.styleSet("subBold", !(Settings.data.subBold === true)) }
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
