pragma Singleton
import QtQuick
import Pylon

// Table des raccourcis. key : touche d'origine ; also : autres touches de la même action, qui s'effacent si on les donne à une autre action ;
// when : any, media (un fichier est ouvert), player (écran de lecture), library (bibliothèque).
QtObject {
    id: root
    // les quatre sauts se règlent dans Controls > Skip Amounts : 3, 10, 60 et 300 ne sont que leurs noms
    readonly property string skipStamp: (Settings.data.skips || [3, 10, 60, 300]).join()
    function jump(n) {
        var v = Number(skipStamp.split(",")[[3, 10, 60, 300].indexOf(Math.abs(n))])
        var t = v % 60 !== 0 ? qsTr("%1 seconds").arg(v) : v === 60 ? qsTr("1 minute") : qsTr("%1 minutes").arg(v / 60)
        return (n < 0 ? qsTr("Jump back %1") : qsTr("Jump forward %1")).arg(t)
    }
    readonly property var groups: [
        { title: qsTr("Basic"), rows: [
            { id: "fullscreen", text: qsTr("Toggle fullscreen"), key: "F" },
            { id: "escape", text: qsTr("Exit fullscreen / close dialog"), key: "Esc" },
            { id: "time", text: qsTr("Show playback position and time"), key: "T", when: "player" },
            { id: "controls", text: qsTr("Show interface controls in fullscreen"), key: "I", when: "player" }] },
        { title: qsTr("Playback"), rows: [
            { id: "play", text: qsTr("Play / pause"), key: "Space", when: "media" },
            { id: "stop", text: qsTr("Stop playback"), key: "S", when: "media" },
            { id: "next", text: qsTr("Next track"), key: "N", also: [">"], when: "player" },
            { id: "prev", text: qsTr("Previous track"), key: "P", also: ["<"], when: "player" },
            { id: "frame", text: qsTr("Next frame"), key: "E", also: ["."], when: "player" },
            { id: "frameBack", text: qsTr("Previous frame"), key: ",", when: "player" },
            { id: "seek:-5", text: qsTr("Jump back 5 seconds"), key: "Left" },
            { id: "seek:5", text: qsTr("Jump forward 5 seconds"), key: "Right" },
            { id: "seek:-3", text: jump(-3), key: "Shift+Left", when: "player" },
            { id: "seek:3", text: jump(3), key: "Shift+Right", when: "player" },
            { id: "seek:-10", text: jump(-10), key: "Alt+Left", when: "player" },
            { id: "seek:10", text: jump(10), key: "Alt+Right", when: "player" },
            { id: "seek:-60", text: jump(-60), key: "Ctrl+Left", when: "player" },
            { id: "seek:60", text: jump(60), key: "Ctrl+Right", when: "player" },
            { id: "seek:-300", text: jump(-300), key: "Ctrl+Alt+Left", when: "player" },
            { id: "seek:300", text: jump(300), key: "Ctrl+Alt+Right", when: "player" },
            { id: "slower", text: qsTr("Slower"), key: "-", when: "player" },
            { id: "normal", text: qsTr("Normal speed"), key: "=", when: "player" },
            { id: "faster", text: qsTr("Faster"), key: "+", when: "player" },
            { id: "bookmark", text: qsTr("Add bookmark"), key: "Ctrl+B", when: "player" }] },
        { title: qsTr("Audio, Subtitles and Video"), rows: [
            { id: "volUp", text: qsTr("Volume up"), key: "Up" },
            { id: "volDown", text: qsTr("Volume down"), key: "Down" },
            { id: "mute", text: qsTr("Mute"), key: "M" },
            { id: "audio", text: qsTr("Next audio track"), key: "B", when: "player" },
            { id: "audioEarlier", text: qsTr("Audio earlier"), key: "J", when: "player" },
            { id: "audioLater", text: qsTr("Audio later"), key: "K", when: "player" },
            { id: "subs", text: qsTr("Next subtitle track"), key: "V", when: "player" },
            { id: "subsEarlier", text: qsTr("Subtitles earlier"), key: "G", when: "player" },
            { id: "subsLater", text: qsTr("Subtitles later"), key: "H", when: "player" },
            { id: "aspect", text: qsTr("Aspect ratio"), key: "A", when: "player" }] },
        { title: qsTr("Windows and Panels"), rows: [
            { id: "open", text: qsTr("Open File(s)"), key: "Ctrl+O" },
            { id: "folder", text: qsTr("Open Folder"), key: "Ctrl+F" },
            { id: "stream", text: qsTr("Open Network Stream"), key: "Ctrl+N", also: ["Ctrl+U"] },
            { id: "left", text: qsTr("Library beside the video"), key: "L", when: "player" },
            { id: "queue", text: qsTr("Show queue"), key: "Q", when: "player" },
            { id: "hide", text: qsTr("Show or hide the interface"), key: "Ctrl+\\", when: "player" },
            { id: "back", text: qsTr("Back in the library"), key: "Backspace", also: ["Alt+Left"], when: "library" },
            { id: "forward", text: qsTr("Forward in the library"), key: "Alt+Right", when: "library" },
            { id: "settings", text: qsTr("Settings"), key: "Ctrl+P" },
            { id: "about", text: qsTr("About Pylon"), key: "Shift+F1" },
            { id: "quit", text: qsTr("Quit Pylon"), key: "Ctrl+Q" }] }]
    readonly property var rows: { var l = []; for (var g of groups) l = l.concat(g.rows); return l }

    // seuls les changements sont enregistrés ; le texte évite de tout refaire quand un autre réglage change
    readonly property string stamp: JSON.stringify([Settings.data.hotkeys || {}, Settings.data.globalHotkeys || {}])
    readonly property var custom: JSON.parse(stamp)[0]
    readonly property var globals: JSON.parse(stamp)[1]
    readonly property var keys: merged(custom)
    readonly property var active: spread(keys)

    function merged(changes) { var m = {}; for (var r of rows) m[r.id] = changes[r.id] === undefined ? r.key : changes[r.id]; return m }
    function meet(a, b) { a = a.when || "any"; b = b.when || "any"; return !(a === "library" && b === "player" || a === "player" && b === "library") }
    function spread(keys) {
        var out = []
        for (var r of rows) {
            if (keys[r.id] === "") continue
            out.push({ id: r.id, when: r.when || "any", seq: keys[r.id] })
            for (var k of r.also || []) if (!rows.some(o => keys[o.id] === k && meet(o, r))) out.push({ id: r.id, when: r.when || "any", seq: k })
        }
        return out
    }
    // autre action qui utilise déjà cette touche au même endroit, ou null
    function clash(keys, id) {
        var me = rows.find(r => r.id === id)
        return keys[id] ? rows.find(r => r.id !== id && keys[r.id] === keys[id] && meet(r, me)) || null : null
    }
    function clashGlobal(keys, id) { return keys[id] ? rows.find(r => r.id !== id && keys[r.id] === keys[id]) || null : null }
    readonly property var keyNames: ({ Space: qsTr("Space"), Shift: qsTr("Shift"), Left: qsTr("Left"), Right: qsTr("Right"), Up: qsTr("Up"), Down: qsTr("Down"), Backspace: qsTr("Backspace"),
                                       Del: qsTr("Del"), Ins: qsTr("Ins"), Return: qsTr("Return"), Enter: qsTr("Enter"), Home: qsTr("Home"), End: qsTr("End"), PgUp: qsTr("PgUp"), PgDown: qsTr("PgDown") })
    function label(seq) { return seq === "Esc" ? qsTr("esc") : (seq || "").replace(/[A-Z][A-Za-z]+/g, w => keyNames[w] || w).replace(/\+(?=.)/g, " + ") }
    function text(id) { return label(keys[id]) }
}
