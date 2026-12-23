import QtQuick
import Pylon

Column {
    id: root
    property bool showcase: false
    property bool expand: false
    component Effect: Column {
        id: ef
        property string label: ""
        property string key: ""
        property var rows: []
        Item { width: 1; height: 24 * Theme.s }
        PanelRule {}
        PanelRow { h: 58; cy: 30; label: ef.label; PToggle { checked: !root.showcase && Fx.get(ef.key, false) === true; onToggled: (v) => Fx.set(ef.key, v, false) } }
        FxSection { rows: ef.rows; showcase: root.showcase; open: root.expand }
    }
    PanelHead { text: qsTr("Defaults"); h: 48 }
    PanelRow { cy: 26; label: qsTr("Audio Track"); ValueField { placeholder: qsTr("Auto"); value: root.showcase ? "1" : Settings.data.audTrack; onEdited: (t) => { Settings.set("audTrack", t.replace(/\D/g, "")); Player.pickDefault("audio") } } }
    PanelRow { cy: 26; label: qsTr("Audio Language"); ValueField { placeholder: qsTr("Auto"); value: root.showcase ? "English" : Settings.data.audLang; onEdited: (t) => { Settings.set("audLang", t.trim()) } } }
    PanelRow { h: 69; cy: 33; label: qsTr("Stereo Mode")
        PButton { width: 68 * Theme.s; height: 32 * Theme.s; text: qsTr("Test"); textColor: Theme.accentMid; fill: Theme.mix(Theme.accent, Theme.panelFootBg, 0.08); kind: "wide"; onClicked: Player.testStereo() } }
    Item { width: 400 * Theme.s; height: 67.5 * Theme.s
        PDropdown { naming: qsTr("Stereo Mode"); inset: 18; x: 20 * Theme.s; width: 360 * Theme.s; height: 48 * Theme.s; value: root.showcase ? 7 : Settings.data.stereo
                    options: [[1, qsTr("Stereo")], [7, qsTr("Mono")], [3, qsTr("Left")], [4, qsTr("Right")], [2, qsTr("Reverse stereo")]]; onPicked: (v) => { Settings.set("stereo", v); Player.setStereo(v) } } }
    PanelRule {}
    PanelHead { text: qsTr("Synchronization"); h: 51.5 }
    PanelRow { h: 62; cy: 26; label: qsTr("Audio Track Delay")
        ValueField { value: (root.showcase ? 0 : Player.audioDelay / 1000).toFixed(3) + " s"; onEdited: (t) => { var v = parseFloat(t.replace(",", ".")); if (!isNaN(v)) Player.setAudioDelayMs(Math.round(Math.max(-60, Math.min(60, v)) * 1000)) } } }
    PSlider { naming: qsTr("Audio Track Delay"); x: 20 * Theme.s; from: -10; to: 10; origin: 0; defaultValue: 0; stepSize: 0.1; labels: ["-10 s", "0 s", "+10 s"]; value: root.showcase ? 0 : Player.audioDelay / 1000; onMoved: (v) => Player.setAudioDelayMs(Math.round(v * 1000)) }
    Item { width: 1; height: 21.5 * Theme.s }
    PanelRule {}
    PanelHead { text: qsTr("Filters"); h: 50.5 }
    PanelRow { h: 46; cy: 18; label: qsTr("Equalizer") }
    Item { width: 400 * Theme.s; height: 58 * Theme.s
        PDropdown { naming: qsTr("Equalizer"); x: 20 * Theme.s; width: 360 * Theme.s; height: 48 * Theme.s; options: Fx.eqOptions; value: root.showcase ? "None" : Settings.data.eqPreset; onPicked: (v) => Fx.setEq(v) } }
    FxSection {
        bodyHeight: 58 + 90 * 11
        open: root.expand
        Repeater {
            model: Fx.eqBands
            Item {
                id: band
                required property string modelData
                required property int index
                readonly property real db: root.showcase ? (index === 0 ? 13.3 : 0) : Number((Settings.data.eqBands || [])[index] || 0)
                x: 16 * Theme.s; y: (60 + 90 * index) * Theme.s; width: 328 * Theme.s; height: 80 * Theme.s
                PText { y: Math.round(16.5 * Theme.s - height / 2); text: band.modelData; color: Theme.textDim }
                ValueField { naming: band.modelData; x: 190 * Theme.s; width: 136 * Theme.s; height: 32 * Theme.s; bordered: false; inset: 12 * Theme.s; textSize: Theme.fontSmall; value: (root.showcase && band.index === 0 ? 12 : band.db).toFixed(1) + " dB"
                             onEdited: (t) => { var v = parseFloat(t.replace(",", ".")); if (!isNaN(v)) Fx.setBand(band.index, Math.max(-20, Math.min(20, v))) } }
                PSlider { naming: band.modelData; y: 44 * Theme.s; width: parent.width; from: -20; to: 20; defaultValue: 0; stepSize: 0.1; value: band.db; onMoved: (v) => Fx.setBand(band.index, v) }
            }
        }
    }
    PanelRow { h: 54; cy: 34; label: qsTr("2 Pass"); PToggle { checked: Settings.data.eq2pass && !root.showcase; onToggled: (v) => Fx.restart("eq2pass", v) } }
    Effect { label: qsTr("Compressor"); key: "cmpOn"; rows: Fx.compressor }
    Effect { label: qsTr("Spatializer"); key: "spaOn"; rows: Fx.spatializer }
    Effect { label: qsTr("Stereo Widener"); key: "widOn"; rows: Fx.widener }
    Item { width: 1; height: 20 * Theme.s }
}
