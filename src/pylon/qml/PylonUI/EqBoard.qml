import QtQuick
import Pylon

// Égaliseur des réglages : 11 curseurs verticaux avec leur valeur, repliables.
Rectangle {
    id: root
    property bool showcase: false
    property bool open: true
    width: 784 * Theme.s
    height: (open ? 490 : 38) * Theme.s
    color: Theme.control
    readonly property real unit: 8 * Theme.s          // 1 dB
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 7 * Theme.s; height: 24 * Theme.s
        spacing: 10 * Theme.s
        PText { anchors.verticalCenter: parent.verticalCenter; text: root.open ? qsTr("Close Equalizer") : qsTr("Open Equalizer") }
        SvgIcon { name: root.open ? "chevron_down" : "chevron_right" }
    }
    Tap { width: parent.width; height: 38 * Theme.s; label: root.open ? qsTr("Close Equalizer") : qsTr("Open Equalizer"); onTapped: root.open = !root.open }
    Repeater {
        model: root.open ? Fx.eqBands : []
        delegate: Item {
            id: band
            required property string modelData
            required property int index
            readonly property real db: root.showcase ? (index === 0 ? 12 : 0) : Number((Settings.data.eqBands || [])[index] || 0)
            function put(v) { Fx.setBand(index, Math.max(-20, Math.min(20, Math.round(v * 10) / 10))) }
            x: (22 + 68 * index) * Theme.s; width: 60 * Theme.s; height: parent.height
            Rectangle {
                id: track
                x: 22 * Theme.s; y: 54 * Theme.s; width: 16 * Theme.s; height: 321 * Theme.s
                radius: 5 * Theme.s; color: Theme.track
                Rectangle { x: Theme.border; width: parent.width - 2 * x; y: knob.y - track.y + knob.height / 2; height: parent.height - y - Theme.border; radius: 3 * Theme.s; color: Theme.accentDim }
            }
            Rectangle {
                id: knob
                x: 18 * Theme.s; width: 24 * Theme.s; height: 8 * Theme.s; radius: 3 * Theme.s
                y: Math.max(track.y + Theme.border, Math.min(track.y + track.height - Theme.border - height, 210.5 * Theme.s - band.db * root.unit))      // aux deux bouts, elle reste dans la piste
                color: Theme.accentMid
            }
            MouseArea {
                x: 14 * Theme.s; width: 32 * Theme.s; y: track.y; height: track.height
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function go(m) { band.put((track.height / 2 - m.y) / root.unit) }
                onPressed: (m) => go(m)
                onPositionChanged: (m) => go(m)
                onDoubleClicked: band.put(0)
            }
            PText { anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(417 * Theme.s - height / 2); text: band.modelData; color: Theme.textDim }
            TextMetrics { id: wide; font.family: "Inter"; font.pixelSize: Theme.fontSmall; text: field.value }
            ValueField { id: field; endPad: 2 * Theme.s; y: 438 * Theme.s; width: parent.width; height: 32 * Theme.s; bordered: false; inset: Math.max(4 * Theme.s, (width - wide.advanceWidth) / 2); textSize: Theme.fontSmall; naming: band.modelData; value: band.db.toFixed(1) + " dB"
                         onEdited: (t) => { var v = parseFloat(t.replace(",", ".")); if (!isNaN(v)) band.put(v) } }
        }
    }
}
