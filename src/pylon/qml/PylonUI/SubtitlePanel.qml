import QtQuick
import Pylon

Column {
    id: root
    property bool showcase: false
    property bool retimable: false          // fichier .srt : vitesse et durée réglables
    readonly property bool timing: showcase || retimable
    function num(t, f) { var v = parseFloat(t.replace(",", ".")); if (!isNaN(v)) f(v) }
    component Slide: Column {
        id: sl
        property string label: ""
        property string valueText: ""
        property real from: 0
        property real to: 1
        property real value: 0
        property real defaultValue: 0
        property real stepSize: 1
        signal moved(real v)
        signal typed(real v)
        PanelRow { h: 60; cy: 27; label: sl.label; ValueField { value: sl.valueText; onEdited: (t) => root.num(t, v => sl.typed(v)) } }
        PSlider { naming: sl.label; x: 20 * Theme.s; from: sl.from; to: sl.to; value: sl.value; defaultValue: sl.defaultValue; stepSize: sl.stepSize; onMoved: (v) => sl.moved(v) }
        Item { width: 1; height: 6 * Theme.s }
    }
    component ColorRow: PanelRow { id: cr; property string key: ""; property string shown: ""
        ValueField { value: root.showcase ? cr.shown : Settings.data[cr.key]; swatch: value
                     onEdited: (t) => { if (/^#?[0-9a-fA-F]{6}$/.test(t.trim())) Fx.restart(cr.key, "#" + t.trim().replace("#", "").toUpperCase()) } } }

    PanelHead { text: qsTr("Defaults"); h: 48 }
    PanelRow { cy: 26; label: qsTr("Subtitle Track"); ValueField { placeholder: qsTr("Auto"); value: root.showcase ? "1" : Settings.data.subTrack; onEdited: (t) => { Settings.set("subTrack", t.replace(/\D/g, "")); Player.pickDefault("subs") } } }
    PanelRow { h: 59.5; cy: 26; label: qsTr("Subtitle Language"); ValueField { placeholder: qsTr("Auto"); value: root.showcase ? "English" : Settings.data.subLang; onEdited: (t) => Settings.set("subLang", t.trim()) } }
    PanelRule {}
    PanelHead { text: qsTr("Synchronization"); h: 51.5 }
    PanelRow { h: 59; cy: 26; label: qsTr("Subtitle Track Delay")
        ValueField { value: (root.showcase ? -4 : Player.subtitleDelay / 1000).toFixed(3) + " s"; onEdited: (t) => root.num(t, v => Player.setSubtitleDelayMs(Math.round(Math.max(-60, Math.min(60, v)) * 1000))) } }
    PSlider { naming: qsTr("Subtitle Track Delay"); x: 20 * Theme.s; from: -10; to: 10; origin: 0; defaultValue: 0; stepSize: 0.1; labels: ["-10 s", "0 s", "+10 s"]; value: root.showcase ? -4 : Player.subtitleDelay / 1000; onMoved: (v) => Player.setSubtitleDelayMs(Math.round(v * 1000)) }
    Item { width: 1; height: 6 * Theme.s }
    Timer { id: later; interval: 600; property real speed: 1; property real factor: 0; onTriggered: Player.setSubtitleTiming(speed, factor) }
    function timingTo(s, f) { later.speed = s; later.factor = f; later.restart() }
    Slide { visible: root.timing; label: qsTr("Subtitle Speed"); from: 1; to: 2; defaultValue: 1; stepSize: 0.001; value: root.showcase ? 1 : (later.running ? later.speed : Player.subtitleSpeed)
            valueText: value.toFixed(3) + " fps"; onMoved: (v) => root.timingTo(v, Player.subtitleFactor); onTyped: (v) => root.timingTo(Math.max(0.1, Math.min(10, v)), Player.subtitleFactor) }
    Slide { visible: root.timing; label: qsTr("Subtitle Duration Factor"); from: 0; to: 5; stepSize: 0.1; value: root.showcase ? 0 : (later.running ? later.factor : Player.subtitleFactor)
            valueText: value.toFixed(3); onMoved: (v) => root.timingTo(Player.subtitleSpeed, v); onTyped: (v) => root.timingTo(Player.subtitleSpeed, Math.max(0, Math.min(20, v))) }
    Item { width: 1; height: 13.5 * Theme.s }
    PanelRule {}
    PanelHead { text: qsTr("Appearance"); h: 50.5 }
    PanelRow { h: 50; cy: 25; label: qsTr("Embedded Sub Format"); PToggle { checked: Settings.data.subFormat && !root.showcase; onToggled: (v) => Fx.restart("subFormat", v) } }
    PanelRow { cy: 26; label: qsTr("Subtitle Font"); ValueField { value: root.showcase ? "Inter" : Settings.data.subFont; placeholder: qsTr("System"); onEdited: (t) => Fx.restart("subFont", t.trim()) } }
    ColorRow { cy: 26; label: qsTr("Text Color"); key: "subColor"; shown: "#B8B8B8" }
    ColorRow { cy: 26; label: qsTr("Outline Color"); key: "subOutlineColor"; shown: "#0C0C0C" }
    Slide { label: qsTr("Outline Thickness"); from: 0; to: 6; stepSize: 1; defaultValue: 4; value: Settings.data.subOutline; valueText: value + " px"; onMoved: (v) => Fx.restart("subOutline", v); onTyped: (v) => Fx.restart("subOutline", Math.round(Math.max(0, Math.min(6, v)))) }
    // libVLC compte la taille à l'envers (16 = normal, plus petit = plus gros) : on montre un pourcentage
    Slide { label: qsTr("Font Size"); from: 60; to: 200; stepSize: 5; defaultValue: 100; value: Math.round(1600 / Settings.data.subSize); valueText: value + " %"
            onMoved: (v) => Fx.restart("subSize", Math.round(1600 / v)); onTyped: (v) => Fx.restart("subSize", Math.round(1600 / Math.max(60, Math.min(200, v)))) }
    Slide { label: qsTr("Vertical Offset"); from: 0; to: 200; stepSize: 5; value: Settings.data.subOffset; valueText: value + " px"; onMoved: (v) => Fx.restart("subOffset", v); onTyped: (v) => Fx.restart("subOffset", Math.round(Math.max(0, Math.min(200, v)))) }
    Slide { label: qsTr("Background Opacity"); from: 0; to: 100; stepSize: 5; value: Settings.data.subBg; valueText: value + " %"; onMoved: (v) => Fx.restart("subBg", v); onTyped: (v) => Fx.restart("subBg", Math.round(Math.max(0, Math.min(100, v)))) }
    PanelRow { h: 60; cy: 30; label: qsTr("Bold"); PToggle { checked: Settings.data.subBold === true; onToggled: (v) => Fx.restart("subBold", v) } }
}
