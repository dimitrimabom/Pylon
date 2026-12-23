pragma Singleton
import QtQuick
import Pylon

// Réglages des filtres (image et son) : bornes, valeurs, préréglages. Seules les valeurs changées sont enregistrées (Settings « fx »).
QtObject {
    id: fx
    function pct(v) { return Number(v.toFixed(2)) + " %" }      // affiché comme dans le design
    function f1(v) { return v.toFixed(1) }
    // [clé, libellé, min, max, défaut, pas, graduations, texte, valeur montrée par le design]
    readonly property var essential: [
        ["hue", qsTr("Hue"), -180, 180, 0, 1, 0, null, 0], ["bri", qsTr("Brightness"), 0, 2, 1, 0.01, 0, null, 1], ["con", qsTr("Contrast"), 0, 2, 1, 0.01, 0, null, 1],
        ["sat", qsTr("Saturation"), 0, 3, 1, 0.01, 3, null, 1], ["gam", qsTr("Gamma"), 0.1, 10, 1, 0.05, 10, null, 1.09], ["sha", qsTr("Sharpen Sigma"), 0, 2, 0, 0.05, 4, null, 0],
        ["ban", qsTr("Banding Removal Radius"), 4, 32, 4, 1, 7, null, 16], ["gra", qsTr("Film Grain Variance"), 0, 10, 0, 0.1, 10, null, 2]]
    readonly property var compressor: [
        ["c1", qsTr("RMS / Peak"), 0, 1, 0.2, 0.01, 0, f1, 0.142], ["c2", qsTr("Attack"), 1.5, 400, 25, 0.5, 0, v => f1(v) + " ms", 29.2], ["c3", qsTr("Release"), 2, 800, 100, 1, 0, v => f1(v) + " ms", 123],
        ["c4", qsTr("Threshold"), -30, 0, -11, 0.1, 0, v => f1(v) + " dB", -11], ["c5", qsTr("Ratio"), 1, 10, 4, 0.1, 0, v => f1(v) + " : 1", 3.73],
        ["c6", qsTr("Knee Radius"), 1, 10, 5, 0.1, 0, v => f1(v) + " dB", 5.39], ["c7", qsTr("Makeup Gain"), 0, 24, 7, 0.1, 0, v => f1(v) + " dB", 7.75]]
    readonly property var spatializer: [["p0", qsTr("Size"), 8], ["p1", qsTr("Width"), 10], ["p2", qsTr("Wet"), 4], ["p3", qsTr("Dry"), 5], ["p4", qsTr("Damp"), 5]].map(p => [p[0], p[1], 0, 10, p[2], 0.1, 10, f1, p[2]])
    readonly property var widener: [
        ["w1", qsTr("Delay Time"), 1, 75, 20, 0.5, 0, v => f1(v) + " ms", 20], ["w2", qsTr("Feedback Gain"), 0, 0.9, 0.2, 0.01, 9, pct, 0.2],
        ["w3", qsTr("Crossfeed"), 0, 0.8, 0.3, 0.01, 8, pct, 0.3], ["w4", qsTr("Dry Mix"), 0, 1, 0.8, 0.01, 10, pct, 0.8]]
    readonly property var threshold: [["tsa", qsTr("Saturation"), 0, 255, 51, 1, 0, null, 51], ["tsi", qsTr("Similarity"), 0, 255, 51, 1, 0, null, 51]]
    readonly property var sepia: [["sep", qsTr("Sepia Intensity"), 0, 3, 0, 0.01, 3, null, 1]]
    readonly property var eqBands: ["Preamp", "60 Hz", "170 Hz", "310 Hz", "600 Hz", "1 KHz", "3 KHz", "6 KHz", "12 KHz", "14 KHz", "16 KHz"]
    readonly property var live: ["hue", "bri", "con", "sat", "gam"]      // pris en compte sans relancer libVLC

    readonly property var values: Settings.data.fx || {}
    function get(key, dflt) { var v = values[key]; return v === undefined ? dflt : v }
    function set(key, v, dflt) {
        var o = Object.assign({}, values)
        if (v === dflt) delete o[key]; else o[key] = v
        Settings.set("fx", o)
        if (live.indexOf(key) >= 0) Player.applyPicture(); else engine.restart()
    }
    // option que libVLC ne prend qu'au démarrage : une seule relance, après la dernière modification
    function restart(key, v) { Settings.set(key, v); engine.restart() }
    property Timer engine: Timer { interval: 700; onTriggered: Player.restyle() }

    function setBand(i, v) {
        var b = (Settings.data.eqBands || []).slice(); while (b.length < 11) b.push(0)
        b[i] = v
        Settings.set("eqBands", b); Settings.set("eqPreset", "Custom"); Player.applyEqualizer()
    }
    function setEq(name) {
        if (name !== "Custom") Settings.set("eqBands", name === "None" ? [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] : Player.eqPreset(name))
        Settings.set("eqPreset", name); Player.applyEqualizer()
    }
    // interrupteur des réglages : éteint, la courbe est gardée de côté pour la prochaine fois
    function switchEq(on) {
        if (!on) { Settings.set("eqLast", { preset: Settings.data.eqPreset, bands: Settings.data.eqBands }); setEq("None"); return }
        var last = Settings.data.eqLast
        if (last && last.preset === "Custom") { Settings.set("eqBands", last.bands); setEq("Custom") } else setEq(last ? last.preset : "Flat")
    }
    readonly property var eqIcons: ({ "Flat": "eq", "Full bass": "eq_full_bass", "Full bass and treble": "eq_full_bass_and_treble", "Full treble": "eq_full_treble", "Large Hall": "eq_large_hall", "Soft rock": "eq_soft_rock" })
    readonly property var eqOptions: [["None", qsTr("None")]].concat(Settings.data.eqPreset === "Custom" ? [["Custom", qsTr("Custom")]] : [],
        Player.eqNames().map(n => [n, n.replace(" and ", " & ").replace("Hall", "hall"), eqIcons[n] || "eq_" + n.toLowerCase()]))

    // --- préréglages : une photo de tous les réglages des onglets Video, Audio et Subtitles ---
    readonly property var keys: ["fx", "flip", "turn", "zoom", "aspect", "crop", "edges", "stereo", "eqPreset", "eqBands", "eq2pass",
                                 "subFont", "subColor", "subOutlineColor", "subOutline", "subBg", "subOffset", "subSize", "subBold", "subFormat"]
    readonly property var seeds: ({
        "Anime": { fx: { sha: 0.6, ban: 16 }, subColor: "#FFFF00", subOutline: 6, subSize: 14, subBold: true },
        "Loud and then Quiet Movies": { fx: { cmpOn: true, c4: -20, c5: 6, c7: 10 } }
    })
    readonly property var presets: Settings.data.presets || Object.assign({}, seeds, Settings.data.subPresets || {})     // subPresets : ceux des versions précédentes
    readonly property var presetNames: Object.keys(presets)
    function apply(name) {
        var d = Settings.defaults(), p = presets[name] || {}
        for (var i = 0; i < keys.length; i++) Settings.set(keys[i], p[keys[i]] !== undefined ? p[keys[i]] : d[keys[i]])
        Settings.set("preset", name)
        Player.setStereo(Settings.data.stereo); Player.applyEqualizer(); Player.applyPicture(); engine.restart()
    }
    function savePreset(name) {
        var all = Object.assign({}, presets), p = {}
        for (var i = 0; i < keys.length; i++) p[keys[i]] = Settings.data[keys[i]]
        all[name] = p
        Settings.set("presets", all); Settings.set("preset", name)
    }
    function newPreset() {
        var n = 1, two = k => qsTr("Custom Preset %1").arg((k < 10 ? "0" : "") + k)
        while (presets[two(n)] !== undefined) n++
        savePreset(two(n))
    }
    function removePreset(name) {
        var all = Object.assign({}, presets); delete all[name]
        Settings.set("presets", all)
        if (Settings.data.preset === name) Settings.set("preset", "Default Preset")
    }
}
