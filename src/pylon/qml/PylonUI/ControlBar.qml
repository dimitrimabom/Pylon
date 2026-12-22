import QtQuick
import QtQuick.Layouts

// Barre de contrôles de 32 unités. Les écarts entre éléments (en unités design) viennent de la capture.
Item {
    id: root
    property bool playing: false
    property real position: 0
    property real volume: 0.35
    property string timeCurrent: "00:00:00"
    property string timeTotal: "00:00:00"
    property real durationSec: 0
    property var marks: []
    property bool syncOn: false
    property var syncCues: []
    property real syncDelay: 0
    signal delayStep(int ms)
    signal cueJump(int dir)
    signal playClicked
    signal prevClicked
    signal nextClicked
    signal seekMoved(real v)
    signal volumeMoved(real v)
    signal muteClicked
    signal audioClicked
    signal subtitlesClicked
    signal settingsClicked
    signal queueClicked
    signal speedClicked
    signal pipClicked
    signal fullscreenClicked
    signal bookmarkClicked
    property var barItems: ["audio", "subs", "settings", "queue"]
    // boutons du groupe de droite : identifiant -> forme
    readonly property var defs: ({
        audio: { vw: 10, vh: 9, stroke: Glyphs.audio }, subs: { vw: 13, vh: 9, stroke: Glyphs.subtitles },
        settings: { vw: 11, vh: 11, stroke: Glyphs.settings }, queue: { vw: 10, vh: 8, stroke: Glyphs.queue },
        pip: { vw: 10, vh: 8, stroke: Glyphs.pip }, fullscreen: { vw: 9, vh: 9, stroke: Glyphs.fullscreen },
        bookmark: { vw: 8, vh: 10, stroke: Glyphs.bookmark }, speed: { vw: 10, vh: 9, stroke: Glyphs.settings }
    })
    function fire(id) {
        if (id === "audio") audioClicked(); else if (id === "subs") subtitlesClicked(); else if (id === "settings") settingsClicked()
        else if (id === "queue") queueClicked(); else if (id === "pip") pipClicked(); else if (id === "fullscreen") fullscreenClicked()
        else if (id === "bookmark") bookmarkClicked(); else if (id === "speed") speedClicked()
    }

    implicitHeight: 32 * Theme.s

    component Gap: Item {
        property real g: 0
        Layout.preferredWidth: g * Theme.s
        Layout.preferredHeight: 1
    }
    component TimeText: Text {
        color: Theme.text
        font.pixelSize: Theme.textPx(7.6)
        font.features: { "tnum": 1 }
    }

    Rectangle { anchors.fill: parent; color: Theme.windowBg }
    Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.borderTop }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.borderBottom }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 17 * Theme.s
        anchors.rightMargin: 11 * Theme.s
        spacing: 0

        IconButton { vw: 6; vh: 8; fillPath: Glyphs.prev; onClicked: root.prevClicked() }
        Gap { g: 10 }
        PlayButton { playing: root.playing; onClicked: root.playClicked() }
        Gap { g: 11 }
        IconButton { vw: 6; vh: 8; fillPath: Glyphs.next; onClicked: root.nextClicked() }
        Gap { g: 21 }
        TimeText { text: root.timeCurrent }
        Gap { g: 11 }
        SeekBar {
            Layout.fillWidth: true
            value: root.position
            duration: root.durationSec
            marks: root.marks
            syncMode: root.syncOn; cues: root.syncCues; delaySec: root.syncDelay
            onDelayStep: (ms) => root.delayStep(ms)
            onCueJump: (d) => root.cueJump(d)
            onMoved: (v) => root.seekMoved(v)
        }
        Gap { g: 9 }
        TimeText { text: root.timeTotal }
        Gap { g: 18 }
        IconButton {
            vw: 12; vh: 10
            strokePath: Glyphs.speaker
            strokeWidth: 1
            onClicked: root.muteClicked()
        }
        Gap { g: 5 }
        VolumeWedge { value: root.volume; onMoved: (v) => root.volumeMoved(v) }
        Gap { g: 16 }
        RowLayout {
            spacing: 14 * Theme.s
            Repeater {
                model: root.barItems
                IconButton {
                    readonly property var d: root.defs[modelData] || root.defs.queue
                    vw: d.vw; vh: d.vh; strokePath: d.stroke
                    onClicked: root.fire(modelData)
                }
            }
        }
    }
}
