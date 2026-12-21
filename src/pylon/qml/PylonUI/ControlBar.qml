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
        IconButton { vw: 10; vh: 9; strokePath: Glyphs.audio; onClicked: root.audioClicked() }
        Gap { g: 13 }
        IconButton { vw: 13; vh: 9; strokePath: Glyphs.subtitles; onClicked: root.subtitlesClicked() }
        Gap { g: 13 }
        IconButton { vw: 11; vh: 11; strokePath: Glyphs.settings; onClicked: root.settingsClicked() }
        Gap { g: 18 }
        IconButton { vw: 10; vh: 8; strokePath: Glyphs.queue; onClicked: root.queueClicked() }
    }
}
