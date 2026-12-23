import QtQuick
import Pylon

Column {
    id: root
    property bool showcase: false
    property int sleepChoice: 0
    property real sleepLeft: 0
    signal sleepPicked(int minutes)
    PanelRow { h: 63; cy: 37; label: qsTr("Show Subtitle Timeline on Seekbar"); PToggle { checked: Settings.data.subBar && !root.showcase; onToggled: (v) => Settings.set("subBar", v) } }
    PanelRow { h: 52; cy: 26; label: qsTr("Show Statistics"); PToggle { checked: Settings.data.showStats && !root.showcase; onToggled: (v) => Settings.set("showStats", v) } }
    PanelRow { visible: root.showcase; h: 52; cy: 26; label: "Reverse"; PToggle {} }      // lecture inversée : impossible avec libVLC, donc masquée dans l'appli
    PanelRow { h: 68; cy: 34; label: qsTr("Sleep Timer")
        PDropdown { inset: 18; width: 220 * Theme.s; height: 48 * Theme.s; value: root.sleepChoice
                    options: [[0, qsTr("Off")], [15, root.name(15)], [30, root.name(30)], [60, root.name(60)]]; onPicked: (v) => root.sleepPicked(v) } }
    function name(m) { return sleepChoice === m && sleepLeft > 0 ? qsTr("%1 min left").arg(Math.ceil(sleepLeft / 60)) : qsTr("%1 minutes").arg(m) }
    PanelRow { h: 68; cy: 34; label: qsTr("Audio Visualizer")
        PDropdown { width: 220 * Theme.s; height: 48 * Theme.s; value: root.showcase ? "" : Settings.data.visualizer
                    options: [["", qsTr("Disabled")], ["spectrometer", qsTr("Spectrometer"), "spectometer_duo"], ["scope", qsTr("Scope"), "scope_duo"], ["spectrum", qsTr("Spectrum"), "spectrum_duo"]]
                    onPicked: (v) => Fx.restart("visualizer", v) } }
    PanelRow { h: 68; cy: 32; label: qsTr("Speed")
        ValueField { height: 32 * Theme.s; bordered: false; inset: 12 * Theme.s; textColor: Theme.textDim
                     value: (root.showcase ? 1 : Math.round(Player.rate * 100) / 100) + "x"
                     onEdited: (t) => { var v = parseFloat(t.replace(",", ".")); if (v > 0) Player.setRate(Math.max(0.25, Math.min(4, v))) } } }
    PSlider { naming: qsTr("Speed"); x: 20 * Theme.s; from: 0.25; to: 2; value: root.showcase ? 1 : Player.rate; defaultValue: 1; stepSize: 0.05; ticks: 7; onMoved: (v) => Player.setRate(v)
              labels: ["0.25", "0.5", "0.75", "1", "1.25", "1.5", "1.75", "2"] }
}
