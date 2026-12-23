pragma Singleton
import QtQuick
import Pylon

// Contenu des pages de réglages. Une ligne : { t: type, text, tip: aide du ⓘ, key: réglage }, plus au besoin
//   get / set : lire et écrire autrement que par la clé ; then : à faire après le changement ; engine : libVLC doit être relancé ;
//   when : ligne montrée ou non ; on : ligne active ou grisée ; pre : écart en plus au-dessus ; demo : valeur de l'image du design ;
//   off : ligne du design que Pylon ne sait pas faire — jamais montrée à l'utilisateur, seulement dans la page de comparaison (--demo set:…).
// Types : toggle, drop, seg, accent, slider, field, num, color, file, button, volume, eq, folders.
QtObject {
    id: root
    readonly property var d: Settings.data
    function opt(k, dflt) { return d[k] === undefined ? dflt : d[k] }
    signal shortcuts                       // la fenêtre des raccourcis est ouverte par Main.qml
    signal ask(string text, string action, var fn)      // confirmation demandée avant d'agir
    function careful(text, action, fn) { if (d.confirm) ask(text, action, fn); else fn() }

    // tampon : quatre réglages libVLC d'un coup
    readonly property var caches: ({ low: [100, 100, 300, 100], normal: [300, 300, 1000, 300], high: [1000, 1000, 3000, 1000] })
    readonly property string caching: {
        if (d.cacheCustom) return "custom"
        var now = [d.fileCache, d.discCache, d.netCache, d.liveCache].join()
        for (var k in caches) if (caches[k].join() === now) return k
        return "custom"
    }
    function setCaching(k) {
        if (k !== "custom") { var c = caches[k]; Settings.set("fileCache", c[0]); Settings.set("discCache", c[1]); Settings.set("netCache", c[2]); Settings.set("liveCache", c[3]) }
        Fx.restart("cacheCustom", k === "custom")
    }
    readonly property bool customCache: caching === "custom"
    function priority() { System.setPriority(Number(d.procPriority) + (d.perfPriority ? 1 : 0)) }
    function skip(i, v) { var s = (d.skips || []).slice(); s[i] = v; Settings.set("skips", s) }
    function devices() { return Player.outputDevices().map(o => [o.id, o.id === "" ? qsTr("System default") : o.name]) }
    function withCustom(list, v, text) { return list.some(o => o[0] === v) ? list : [[v, text]].concat(list) }
    function percent(v) { return Math.round(1600 / v) + " %" }
    readonly property var mouse: [["none", qsTr("Nothing")], ["play", qsTr("Play / Pause")], ["fullscreen", qsTr("Toggle fullscreen")], ["mute", qsTr("Mute")], ["hide", qsTr("Show or hide the interface")]]
    readonly property var wheel: [["none", qsTr("Nothing")], ["volume", qsTr("Volume")], ["seek", qsTr("Seek")]]

    readonly property var nav: [
        ["", qsTr("App")], ["general", qsTr("General"), "preferences"], ["interface", qsTr("Interface"), "interface"], ["privacy", qsTr("Privacy"), "privacy"], ["controls", qsTr("Controls"), "hotkeys"],
        ["", qsTr("Media")], ["playback", qsTr("Playback"), "playback"], ["video", qsTr("Video"), "video"], ["audio", qsTr("Audio"), "audio"], ["subtitles", qsTr("Subtitles"), "subtitles"], ["library", qsTr("Library"), "folder"],
        ["", qsTr("System")], ["network", qsTr("Network"), "streaming"], ["performance", qsTr("Performance"), "preferences"], ["recording", qsTr("Recording"), "record"], ["extensions", qsTr("Extensions"), "plugins"]]

    readonly property var pages: ({
        general: { title: qsTr("Global Settings"), body: [
            { title: qsTr("Appearance"), rows: [
                { t: "drop", text: qsTr("Interface language"), key: "language", demo: "en", opts: [["", qsTr("System language")], ["en", "English"], ["fr", "Français"]] },
                { t: "seg", text: qsTr("Theme"), key: "theme", demo: "dark", opts: [["dark", qsTr("Dark")], ["light", qsTr("Light")], ["system", qsTr("System")]] },
                { t: "accent", text: qsTr("Accent color"), key: "accent" }] },
            { title: qsTr("Startup"), rows: [
                { t: "button", text: qsTr("Default player"), label: qsTr("Choose in Windows"), wide: true, extra: true, when: () => System.canBeDefault, act: () => System.chooseDefault(), tip: qsTr("Opens the Windows page where you can choose Pylon for your videos and music. Windows doesn't let a program do it by itself.") },
                { t: "toggle", text: qsTr("Show confirmation and error dialogs"), key: "confirm", demo: false, tip: qsTr("Asks before clearing or resetting something, and shows playback errors in a window instead of a short message.") },
                { t: "toggle", text: qsTr("Check for updates automatically"), key: "updates", demo: false, then: v => { if (v) System.checkUpdate() }, tip: qsTr("Each time Pylon starts, asks GitHub whether a newer version exists. Nothing is downloaded and nothing about you is sent.") }] },
            { title: qsTr("Diagnostics"), rows: [
                { t: "toggle", text: qsTr("Developer mode"), off: true, demo: false, tip: "." },
                { t: "toggle", text: qsTr("Save a log"), key: "log", engine: true, demo: true, tip: qsTr("Writes what the playback engine does to a file. Useful when something doesn't play and you want to report it.") },
                { t: "file", text: qsTr("Log file"), key: "logFile", engine: true, demo: "", on: () => d.log, hold: "pylon.log", save: true, tip: qsTr("Where the log is saved. Left empty, it goes to Pylon's own data folder.") },
                { t: "drop", text: qsTr("Log details"), key: "logLevel", engine: true, demo: 0, on: () => d.log, opts: [[0, qsTr("Errors only")], [1, qsTr("Errors and warnings")], [2, qsTr("Everything")]], tip: qsTr("“Everything” makes large files: use it only while looking for a problem.") }] }],
            more: [{ title: "", rows: [
                { t: "toggle", text: qsTr("Show minor warnings"), off: true, demo: false, tip: "." },
                { t: "field", text: qsTr("Additional command line options"), key: "cmdline", engine: true, demo: "", tip: qsTr("VLC options, for example --no-osd. An option VLC doesn't know is ignored.") },
                { t: "drop", text: qsTr("Log format"), key: "logFormat", engine: true, demo: "text", on: () => d.log, opts: [["text", qsTr("Plain text")], ["html", "HTML"]], tip: qsTr("Plain text opens anywhere. HTML adds colors and opens in a browser.") },
                { t: "toggle", text: qsTr("Collect playback statistics"), key: "stats", engine: true, demo: true, tip: qsTr("Bitrate, decoded and lost frames, shown by “Show Statistics”. They stay on your computer.") }] }] },

        interface: { title: qsTr("Interface Settings"), body: [
            { title: qsTr("Skin"), rows: [
                { t: "toggle", text: qsTr("Use a custom skin"), off: true, demo: true, tip: "." },
                { t: "file", text: qsTr("Skin file"), off: true, demo: "", tip: "." }] },
            { title: qsTr("Window"), rows: [
                { t: "drop", text: qsTr("Interface size"), key: "uiScale", extra: true, tip: qsTr("Automatic follows the width of your screen."), opts: [[0, qsTr("Automatic")], [0.75, "75 %"], [0.9, "90 %"], [1, "100 %"], [1.1, "110 %"], [1.25, "125 %"], [1.5, "150 %"]] },
                { t: "toggle", text: qsTr("Play video inside main window"), off: true, demo: true, tip: "." },
                { t: "drop", text: qsTr("Resize window to fit video"), key: "fitWindow", demo: "never", opts: [["never", qsTr("Never")], ["open", qsTr("When a video opens")]], tip: qsTr("Gives the window the size of the video, without going past the edges of the screen.") },
                { t: "toggle", text: qsTr("Remember window size and position"), key: "rememberWindow", demo: true },
                { t: "toggle", text: qsTr("Keep window above other windows"), key: "onTop", demo: false, tip: qsTr("Pylon stays visible while you use another program.") },
                { t: "toggle", text: qsTr("Show window decorations"), off: true, demo: true, tip: "." },
                { t: "toggle", text: qsTr("Show the file name in the title bar"), key: "titleFile", demo: true, tip: qsTr("Turned off, the title bar and the taskbar only say “Pylon”.") },
                { t: "drop", text: qsTr("Open fullscreen on"), key: "fsScreen", demo: "current", tip: qsTr("The screen used by fullscreen when you have several."),
                  opts: [["current", qsTr("Current screen")]].concat(Qt.application.screens.map((s, i) => [i, qsTr("Screen %1").arg(i + 1) + " (" + s.width + " × " + s.height + ")"])) }] },
            { title: qsTr("Playback Controls"), rows: [
                { t: "toggle", text: qsTr("Start in compact mode"), key: "compact", demo: false, tip: qsTr("Starts with only the picture. Move the pointer to the top or bottom edge to see the controls.") },
                { t: "drop", text: qsTr("Auto-hide the controls"), key: "autohide", demo: "fullscreen", opts: [["fullscreen", qsTr("In fullscreen only")], ["always", qsTr("Always")], ["never", qsTr("Never")]], tip: qsTr("When the bars over the video fade away.") },
                { t: "slider", text: qsTr("Hide after"), key: "hideAfter", demo: 0.5, ticks: 20, from: 0, to: 10, step: 0.5, dflt: 2.5, labels: ["0 s", "5 s", "10s"], tight: true },
                { t: "toggle", text: qsTr("Show controls in fullscreen"), key: "fsControls", demo: true, tip: qsTr("Turned off, the bars stay hidden in fullscreen. Keyboard and right click still work, and the I key brings the bars back.") }] }],
            more: [] },

        privacy: { title: qsTr("Privacy Settings"), body: [
            { title: qsTr("History"), rows: [
                { t: "toggle", text: qsTr("Save recently played items"), key: "history", demo: true, tip: qsTr("Fills “Open Recent” and the most used places on the home page. It never leaves your computer.") },
                { t: "toggle", text: qsTr("Remember the playback position"), key: "remember", demo: true, tip: qsTr("Lets you pick up a video where you stopped.") },
                { t: "field", text: qsTr("Never remember items matching"), key: "neverMatch", demo: "", tip: qsTr("Words or patterns separated by commas, for example: private, *.tmp.mp4. A file whose path matches leaves no trace.") },
                { t: "button", text: qsTr("Clear history now"), label: qsTr("Clear"), done: qsTr("Cleared"), act: ok => careful(qsTr("Clear the history? Playback positions and recent items will be lost."), qsTr("Clear"), () => { Library.clearHistory(); ok() }), tip: qsTr("Forgets recent items, playback positions and most used places. Your files, playlists and bookmarks are not touched.") }] },
            { title: qsTr("Network"), rows: [
                { t: "toggle", text: qsTr("Fetch titles and cover art from the internet"), off: true, demo: false, tip: "." },
                { t: "toggle", text: qsTr("Submit played tracks to last.fm"), off: true, demo: false, tip: "." },
                { t: "field", text: qsTr("Last.fm username"), off: true, demo: "", tip: "." }, { t: "field", text: qsTr("Last.fm username"), off: true, demo: "", tip: "." }, { t: "field", text: qsTr("Last.fm submission URL"), off: true, demo: "", tip: "." }] }], more: [] },

        controls: { title: qsTr("Mouse, Keyboard & Remote Controls"), body: [
            { title: qsTr("Keyboard Shortcuts"), rows: [
                { t: "button", text: qsTr("Defaults"), label: qsTr("Edit Keyboard Shortcuts"), wide: true, act: () => root.shortcuts() },
                { t: "button", text: qsTr("Reset all shortcuts"), label: qsTr("Reset"), wide: true, done: qsTr("Done"), act: ok => careful(qsTr("Give every shortcut its original key back?"), qsTr("Reset"), () => { Settings.set("hotkeys", {}); Settings.set("globalHotkeys", {}); ok() }) }] },
            { title: qsTr("Skip Amounts"), rows: [qsTr("Very short skip"), qsTr("Short skip"), qsTr("Medium skip"), qsTr("Long skip")].map((n, i) => (
                { t: "num", text: n, demo: [3, 10, 60, 300][i], min: 1, max: 3600, unit: " s", get: () => d.skips[i], set: v => skip(i, v), pre: i ? 2 : 1 })) },
            { title: qsTr("Mouse"), pre: 1, rows: [
                { t: "drop", text: qsTr("Single click on the video"), key: "clickAction", demo: "play", opts: mouse },
                { t: "drop", text: qsTr("Double click on the video"), key: "doubleAction", demo: "fullscreen", opts: mouse },
                { t: "drop", text: qsTr("Scroll wheel"), key: "wheelAction", demo: "volume", opts: wheel },
                { t: "drop", text: qsTr("Horizontal scroll"), key: "hwheelAction", demo: "seek", opts: wheel },
                { t: "toggle", text: qsTr("Reverse scroll direction"), key: "wheelReverse", demo: false }] },
            { title: qsTr("Remotes"), rows: [
                { t: "toggle", text: qsTr("Web remote control"), off: true, demo: false }, { t: "field", text: qsTr("Port"), off: true, demo: "", pre: 1 }] }], more: [] },

        playback: { title: qsTr("Playback Preferences"), body: [
            { title: qsTr("Startup"), rows: [
                { t: "drop", text: qsTr("Continue where you left off"), key: "resumeMode", demo: "always", opts: [["always", qsTr("Always")], ["ask", qsTr("Ask me")], ["never", qsTr("Never")]], tip: qsTr("What to do when you open a video you already watched part of.") },
                { t: "toggle", text: qsTr("Start playing as soon as a file opens"), key: "autoplay", demo: true, tip: qsTr("Turned off, the file opens paused on its first picture.") },
                { t: "slider", text: qsTr("Default playback speed"), key: "speed", demo: 1, from: 0.25, to: 2, step: 0.05, dflt: 1, ticks: 7, labels: ["0.25", "0.5", "0.75", "1", "1.25", "1.5", "1.75", "2"], underKnob: true },
                { t: "toggle", text: qsTr("Pause when another app uses audio"), off: true, demo: true, tip: "." }] },
            { title: qsTr("Tracks"), rows: [
                { t: "drop", text: qsTr("Preferred video quality"), key: "maxQuality", engine: true, demo: -1, opts: [[-1, qsTr("Best available")], [1080, "1080p"], [720, "720p"], [576, "576p"], [360, "360p"], [240, "240p"]], tip: qsTr("For streams offered in several sizes. A lower quality uses less data.") },
                { t: "drop", text: qsTr("Preferred menu language"), off: true, demo: "en", opts: [["en", "English"]], tip: "." },
                { t: "field", text: qsTr("Default audio track"), key: "audTrack", demo: "1", hold: qsTr("Automatic"), clean: t => t.replace(/\D/g, ""), then: () => Player.pickDefault("audio"), tip: qsTr("1 is the first track of the file. Left empty, the file decides.") },
                { t: "field", text: qsTr("Default subtitle track"), key: "subTrack", demo: "1", hold: qsTr("Automatic"), clean: t => t.replace(/\D/g, ""), then: () => Player.pickDefault("subs"), tip: qsTr("1 is the first subtitle of the file, 0 shows none. Left empty, the file decides.") }] },
            { title: qsTr("Order"), rows: [
                { t: "drop", text: qsTr("Repeat"), key: "repeatMode", demo: "off", then: v => Player.setRepeat(v), opts: [["off", qsTr("Off")], ["all", qsTr("The whole queue")], ["one", qsTr("The current file")]], tip: qsTr("What Pylon starts with. The repeat button of the queue changes it for the current session.") },
                { t: "toggle", text: qsTr("Shuffle"), key: "shuffle", demo: true, tip: qsTr("Mixes the queue each time you start a new one.") },
                { t: "toggle", text: qsTr("Stop after each item"), key: "stopAfter", demo: true, tip: qsTr("The next file waits until you ask for it.") },
                { t: "drop", text: qsTr("When playback finishes"), key: "whenDone", demo: "stop", opts: [["stop", qsTr("Stop")], ["library", qsTr("Go back to the library")], ["quit", qsTr("Quit Pylon")]], tip: qsTr("After the last file of the queue.") }] },
            { title: qsTr("Seeking"), rows: [
                { t: "toggle", text: qsTr("Seek precisely"), key: "precise", engine: true, demo: true, tip: qsTr("Lands exactly where you click. Turned off, seeking is faster but may land a few seconds away.") }] }], more: [] },

        video: { title: qsTr("Video Defaults"), body: [
            { title: qsTr("Output"), rows: [
                { t: "toggle", text: qsTr("Enable video"), key: "videoOn", engine: true, demo: true, tip: qsTr("Turned off, only the sound is played.") },
                { t: "toggle", text: qsTr("Start videos in fullscreen"), key: "startFull", demo: false, tip: qsTr("Music still opens in the window.") },
                { t: "toggle", text: qsTr("Stop the screensaver during playback"), key: "keepAwake", demo: true, tip: qsTr("The screen stays on while a video plays, not while it is paused.") },
                { t: "toggle", text: qsTr("Play video as desktop wallpaper"), off: true, demo: false, tip: "." }] },
            { title: qsTr("Picture"), rows: Fx.essential.slice(0, 5).map(f => ({ t: "slider", text: f[1], demo: f[4], from: f[2], to: f[3], step: f[5], dflt: f[4], ticks: f[6], get: () => Number(Fx.get(f[0], f[4])), set: v => Fx.set(f[0], v, f[4]) })).concat([
                { t: "button", text: qsTr("Reset picture"), label: qsTr("Reset"), act: ok => careful(qsTr("Give the picture its original colors back?"), qsTr("Reset"), () => { for (var f of Fx.essential.slice(0, 5)) Fx.set(f[0], f[4], f[4]); ok() }), done: qsTr("Done") }]) },
            { title: qsTr("Deinterlacing"), rows: [
                { t: "drop", text: qsTr("Deinterlacing"), key: "deint", engine: true, demo: -1, opts: [[-1, qsTr("Automatic")], [1, qsTr("On")], [0, qsTr("Off")]], tip: qsTr("Removes the comb-like lines of old TV recordings and DVDs.") },
                { t: "drop", text: qsTr("Method"), key: "deintMode", engine: true, demo: "auto", on: () => d.deint !== 0, opts: [["auto", qsTr("Automatic")], ["blend", "Blend"], ["bob", "Bob"], ["linear", "Linear"], ["x", "X"], ["yadif", "Yadif"], ["yadif2x", "Yadif (2x)"]], tip: qsTr("Yadif gives the best picture, Blend is the lightest for the computer.") }] },
            { title: qsTr("Framing"), rows: [
                { t: "drop", text: qsTr("Aspect ratio"), key: "aspect", demo: "", opts: [["", qsTr("Automatic")], ["16:9", "16:9"], ["4:3", "4:3"], ["1:1", "1:1"], ["21:9", "21:9"]], tip: qsTr("Stretches the picture to this shape.") },
                { t: "drop", text: qsTr("Crop"), key: "crop", demo: "", opts: [["", qsTr("None")], ["16:9", "16:9"], ["4:3", "4:3"], ["1:1", "1:1"], ["2.35:1", "2.35:1"]], tip: qsTr("Cuts the edges to this shape, for example to remove black bars.") }] }], more: [] },

        audio: { title: qsTr("Audio Defaults"), body: [
            { title: qsTr("Output"), rows: [
                { t: "toggle", text: qsTr("Enable audio"), key: "audioOn", engine: true, demo: true, tip: qsTr("Turned off, videos play without sound and the sound card stays free.") },
                { t: "drop", text: qsTr("Output device"), key: "audioDevice", demo: "", then: v => Player.setOutputDevice(v), list: () => withCustom(devices(), d.audioDevice, d.audioDevice === "" ? qsTr("System default") : qsTr("Unplugged device")), opts: [["", qsTr("System default")]], tip: qsTr("Where the sound comes out. The list shows what is plugged in right now.") },
                { t: "drop", text: qsTr("Speaker setup"), key: "stereo", demo: 1, then: v => Player.setStereo(v), opts: [[1, qsTr("Stereo")], [7, qsTr("Mono")], [3, qsTr("Left")], [4, qsTr("Right")], [2, qsTr("Reverse stereo")]], demoText: "Automatic", tip: qsTr("Mono plays the same sound on both sides. Left and Right keep a single channel.") }] },
            { title: qsTr("Volume"), rows: [
                { t: "slider", text: qsTr("Maximum volume"), key: "maxVolume", demo: 200, from: 100, to: 300, step: 5, dflt: 200, ticks: 8, labels: ["100%", "200%", "300%"], then: v => { if (Player.volume > v / 100) Player.setVolume(v / 100) } },
                { t: "volume", text: qsTr("Startup volume"), pre: 5, tip: qsTr("Either the volume you had when you closed Pylon, or always the same one.") },
                { t: "num", text: qsTr("Volume step"), key: "volumeStep", demo: 1, min: 1, max: 50, pre: 6, tip: qsTr("How much one press of the volume key, or one notch of the wheel, changes the volume.") }] },
            { title: qsTr("Loudness"), pre: 1, rows: [
                { t: "toggle", text: qsTr("Normalize loudness"), key: "normOn", engine: true, demo: false, tip: qsTr("Evens out the volume between files that are too quiet and files that are too loud.") },
                { t: "num", text: qsTr("Target level"), key: "normLevel", engine: true, demo: 1, min: 0.5, max: 10, dec: 1, on: () => d.normOn, pre: 1, tip: qsTr("From 0.5 (soft) to 10 (loud). 1.6 suits most files.") },
                { t: "toggle", text: qsTr("Night mode"), demo: false, get: () => Fx.get("cmpOn", false) === true, set: v => Fx.set("cmpOn", v, false), pre: 1, tip: qsTr("Softens explosions and lifts quiet voices. It is the compressor of the audio panel, where you can adjust it.") },
                { t: "drop", text: qsTr("Replay gain"), key: "gainMode", engine: true, demo: "none", opts: [["none", qsTr("Off")], ["track", qsTr("Per track")], ["album", qsTr("Per album")]], tip: qsTr("Uses the volume written in music files so that they all play equally loud.") },
                { t: "num", text: qsTr("Replay gain preamp"), key: "gainPreamp", engine: true, demo: "0.0", min: -20, max: 20, dec: 1, on: () => d.gainMode !== "none", pre: 1, tip: qsTr("Added to the volume written in the file.") }] },
            { title: qsTr("Effects"), rows: [
                { t: "toggle", text: qsTr("Equalizer"), demo: false, get: () => d.eqPreset !== "None", set: v => Fx.switchEq(v), tip: qsTr("Raises or lowers each range of the sound, from bass to treble.") },
                { t: "drop", text: qsTr("Equalizer preset"), demo: "None", get: () => d.eqPreset, set: v => Fx.setEq(v), list: () => Fx.eqOptions.map(o => [o[0], o[1]]), opts: [["None", qsTr("None")]], tip: qsTr("Ready-made curves. Moving a slider makes your own.") },
                { t: "eq", text: qsTr("Close Equalizer"), pre: 1 },
                { t: "toggle", text: qsTr("Two-pass"), pre: -1, key: "eq2pass", engine: true, demo: false, tip: qsTr("Applies the equalizer twice, for a stronger effect.") },
                { t: "toggle", text: qsTr("Spatial audio"), key: "spatialOn", engine: true, demo: false, tip: qsTr("Makes the sound seem to come from around you.") },
                { t: "drop", text: qsTr("Spatial audio mode"), key: "spatialMode", engine: true, demo: "headphone", on: () => d.spatialOn, opts: [["headphone", qsTr("Headphone virtualization")], ["room", qsTr("Room")]], tip: qsTr("The first one is made for headphones and films in 5.1. Room adds the echo of a room.") },
                { t: "toggle", text: qsTr("Stereo widening"), demo: false, get: () => Fx.get("widOn", false) === true, set: v => Fx.set("widOn", v, false), tip: qsTr("Pushes left and right further apart. Its sliders are in the audio panel.") }] }], more: [] },

        subtitles: { title: qsTr("Subtitle Defaults"), body: [
            { title: qsTr("Tracks & Languages"), rows: [
                { t: "toggle", text: qsTr("Enable subtitles"), key: "subsOn", demo: true, then: v => Player.showSubtitles(v), tip: qsTr("Turned off, files open without subtitles. The V key still brings them back.") },
                { t: "drop", text: qsTr("Preferred language"), key: "subLang", demo: "", list: () => withCustom(langs, d.subLang, d.subLang), opts: [["", qsTr("System language")]], tip: qsTr("Picked first when a video has several subtitles. Used from the next video.") },
                { t: "drop", text: qsTr("Text encoding"), key: "subEncoding", engine: true, demo: "", opts: [["", qsTr("Automatic")], ["UTF-8", qsTr("Universal (UTF-8)")], ["Windows-1252", qsTr("Western European")], ["Windows-1250", qsTr("Central European")], ["Windows-1251", qsTr("Cyrillic")], ["Windows-1253", qsTr("Greek")], ["Windows-1254", qsTr("Turkish")], ["Windows-1255", qsTr("Hebrew")], ["Windows-1256", qsTr("Arabic")], ["GB18030", qsTr("Chinese (simplified)")], ["Big5", qsTr("Chinese (traditional)")], ["Shift_JIS", qsTr("Japanese")], ["EUC-KR", qsTr("Korean")]], tip: qsTr("Change it when accents show up as strange characters.") }] },
            { title: qsTr("Loading Subtitles"), rows: [
                { t: "toggle", text: qsTr("Load subtitle files automatically"), key: "subAuto", engine: true, demo: true, tip: qsTr("Uses the subtitle files placed next to the video.") },
                { t: "drop", text: qsTr("File name matching"), key: "subFuzzy", engine: true, demo: 3, on: () => d.subAuto, opts: [[4, qsTr("Exactly the video's name")], [3, qsTr("Title with extra characters")], [2, qsTr("Any file containing the title")], [1, qsTr("Any subtitle file")]], tip: qsTr("“Title with extra characters” finds Movie.fr.srt for Movie.mp4.") }] },
            { title: qsTr("Appearance"), pre: 1, rows: [
                { t: "field", text: qsTr("Font"), key: "subFont", engine: true, demo: "System, sans-serif", hold: qsTr("System, sans-serif"), plain: true, tip: qsTr("The name of a font installed on your computer.") },
                { t: "seg", text: qsTr("Size values"), key: "subUnit", engine: true, demo: "rel", opts: [["rel", qsTr("Relative")], ["px", qsTr("Pixels")]], pre: 2, tip: qsTr("Relative follows the height of the video. Pixels keeps the same size everywhere.") },
                { t: "drop", text: qsTr("Font size"), key: "subSize", engine: true, demo: 16, demoText: "Automatic", when: () => d.subUnit !== "px", list: () => withCustom([[20, qsTr("Smaller")], [18, qsTr("Small")], [16, qsTr("Normal")], [12, qsTr("Large")], [9, qsTr("Larger")]], d.subSize, percent(d.subSize)), opts: [], pre: 1 },
                { t: "num", text: qsTr("Font size"), key: "subPixels", engine: true, min: 8, max: 300, unit: " px", extra: true, when: () => d.subUnit === "px", pre: 1 },
                { t: "toggle", text: qsTr("Bold"), key: "subBold", engine: true, demo: false },
                { t: "color", text: qsTr("Text color"), key: "subColor", engine: true, demo: "#FFFFFF" },
                { t: "slider", text: qsTr("Text opacity"), key: "subOpacity", engine: true, demo: 50, from: 0, to: 100, step: 5, dflt: 100, ticks: 10, labels: ["0%", "50%", "100%"] },
                { t: "drop", text: qsTr("Outline thickness"), key: "subOutline", engine: true, demo: 4, list: () => withCustom([[0, qsTr("None")], [2, qsTr("Thin")], [4, qsTr("Normal")], [6, qsTr("Thick")]], d.subOutline, d.subOutline + " px"), opts: [[4, qsTr("Normal")]] },
                { t: "color", text: qsTr("Outline color"), key: "subOutlineColor", engine: true, demo: "#000000" },
                { t: "toggle", text: qsTr("Shadow"), key: "subShadow", engine: true, demo: true }] }], more: [] },

        library: { title: qsTr("Playlists, Folders & Files"), body: [
            { title: qsTr("Opening Files"), rows: [
                { t: "toggle", text: qsTr("Only allow one Pylon window"), key: "oneWindow", demo: false, tip: qsTr("Starting Pylon again brings back the window that is already open.") },
                { t: "toggle", text: qsTr("Apply to files opened from the file manager"), key: "oneExplorer", demo: false, demoOff: true, on: () => d.oneWindow, tip: qsTr("A file you double-click opens in the same window. Turned off, it gets its own.") },
                { t: "toggle", text: qsTr("Add to the playlist instead of replacing it"), key: "oneEnqueue", demo: false, demoOff: true, on: () => d.oneWindow && d.oneExplorer, tip: qsTr("The file joins the end of the queue and what you are watching goes on.") },
                { t: "drop", text: qsTr("When opening a folder"), key: "deepFolders", demo: true, opts: [[true, qsTr("Include subfolders")], [false, qsTr("Only this folder")]], tip: qsTr("For “Open Folder” and for folders dropped on Pylon.") },
                { t: "toggle", text: qsTr("Show hidden files"), key: "showHidden", demo: false, then: () => Library.rescan(), tip: qsTr("Also lists the files Windows hides and those whose name starts with a dot.") }] },
            { title: qsTr("Metadata & Artwork"), rows: [
                { t: "drop", text: qsTr("Fetch titles and artwork"), off: true, demo: 0, opts: [[0, "From the file only"]], tip: "." },
                { t: "toggle", text: qsTr("Use the media library"), off: true, demo: true, tip: "." }] }],
            more: [{ title: "", rows: [{ t: "folders", text: qsTr("Media folders"), extra: true, tip: Library.hasFfmpeg ? "" : qsTr("Thumbnails, music tags and waveforms need ffmpeg, which isn't on this computer. Install it with “winget install Gyan.FFmpeg”, then restart Pylon.") }] }] },

        network: { title: qsTr("Network Connections & Security"), body: [
            { title: qsTr("Buffering"), rows: [
                { t: "drop", text: qsTr("Buffering"), demo: "normal", get: () => caching, set: v => setCaching(v), opts: [["low", qsTr("Low")], ["normal", qsTr("Normal")], ["high", qsTr("High")], ["custom", qsTr("Custom")]], tip: qsTr("How much is read in advance. High means fewer interruptions on a weak connection, but playback starts later.") }].concat(
                [["fileCache", qsTr("Local files")], ["discCache", qsTr("Discs")], ["netCache", qsTr("Network streams")], ["liveCache", qsTr("Live capture")]].map((c, i) => (
                { t: "num", text: c[1], key: c[0], engine: true, demo: "", demoOff: true, min: 0, max: 60000, unit: " ms", on: () => customCache, pre: 2, off: c[0] === "discCache" || c[0] === "liveCache" }))) },
            { title: qsTr("Proxy"), pre: 1, rows: [
                { t: "field", text: qsTr("HTTP proxy"), key: "proxy", engine: true, demo: "", hold: qsTr("System proxy"), plain: true, pre: 0, clean: t => t.trim(), tip: qsTr("For example http://user@proxy.example.com:8080. Left empty, Pylon uses the one of your system.") },
                { t: "field", text: qsTr("HTTP proxy password"), key: "proxyPassword", engine: true, demo: "", secret: true, pre: 2, tip: qsTr("Only if the proxy asks for one. It is saved unencrypted on this computer.") }] },
            { title: qsTr("Security"), pre: 1, rows: [
                { t: "toggle", text: qsTr("Verify certificates against the system trust store"), key: "systemTrust", engine: true, demo: true, tip: qsTr("Checks that a secure stream really comes from the site it claims. Leave it on.") },
                { t: "drop", text: qsTr("Cipher preference"), key: "cipher", engine: true, demo: "NORMAL", opts: [["PERFORMANCE", qsTr("Faster")], ["NORMAL", qsTr("Balanced")], ["SECURE128", qsTr("Strong (128 bits)")], ["SECURE256", qsTr("Strongest (256 bits)")]], tip: qsTr("How secure streams are encrypted. An old server may refuse the strongest ones.") }] }], more: [] },

        performance: { title: qsTr("Performance Settings"), body: [
            { title: qsTr("Decoding"), rows: [
                { t: "drop", text: qsTr("Hardware-accelerated decoding"), key: "hwdec", engine: true, demo: "any", opts: [["any", qsTr("Automatic")], ["d3d11va", "Direct3D 11"], ["dxva2", "DirectX (DXVA 2.0)"], ["none", qsTr("Off")]], tip: qsTr("Uses your graphics card to decode video. Turn it off if you see green or broken pictures.") },
                { t: "drop", text: qsTr("Video post-processing"), key: "postproc", engine: true, demo: 0, opts: [[0, qsTr("Off")], [2, qsTr("Light")], [4, qsTr("Medium")], [6, qsTr("Strong")]], tip: qsTr("Smooths the blocks of very compressed videos. Heavier for the computer.") },
                { t: "drop", text: qsTr("Skip the H.264 loop filter"), key: "perfLoop", engine: true, demo: 0, opts: [[0, qsTr("Never")], [1, qsTr("Non-reference frames")], [2, qsTr("Bidirectional frames")], [3, qsTr("Non-key frames")], [4, qsTr("Always")]], tip: qsTr("Makes heavy videos lighter on a slow computer, at the cost of a little picture quality.") },
                { t: "num", text: qsTr("Decoding threads"), key: "perfThreads", engine: true, demo: 0, min: 0, max: 64, pre: 1, tip: qsTr("How many processor cores decode the video. 0 lets Pylon choose, which is right for almost everyone.") }] },
            { title: qsTr("Smooth Playback"), pre: 1, rows: [
                { t: "toggle", text: qsTr("Drop frames when the system can't keep up"), key: "perfDrop", engine: true, demo: true },
                { t: "toggle", text: qsTr("Give Pylon real-time priority"), key: "perfPriority", demo: false, then: () => priority() },
                { t: "num", text: qsTr("Process priority"), key: "procPriority", demo: 0, min: -2, max: 2, pre: 1, then: () => priority(), tip: qsTr("From −2 (other programs first) to 2 (Pylon first). 0 is normal.") },
                { t: "button", text: qsTr("Rescan plugins"), label: qsTr("Rescan"), wide: true, off: true, pre: 1 }] }],
            more: [{ title: qsTr("Developer"), rows: [
                { t: "drop", text: qsTr("Encoder"), off: true, demo: 0, opts: [[0, "Automatic"]], tip: "." }, { t: "drop", text: qsTr("Decoder"), off: true, demo: 0, opts: [[0, "Automatic"]], tip: "." },
                { t: "drop", text: qsTr("Clock synchronisation"), key: "clockSync", engine: true, demo: -1, opts: [[-1, qsTr("Default")], [0, qsTr("Off")], [1, qsTr("On")]], tip: qsTr("Follows the clock of a live stream. Leave it alone unless a live stream drifts.") },
                { t: "num", text: qsTr("Clock jitter"), key: "clockJitter", engine: true, demo: 5000, min: 0, max: 60000, unit: " ms", pre: 1, tip: qsTr("The delay variation Pylon accepts from a stream before correcting it.") },
                { t: "num", text: qsTr("Clock reference averaging"), key: "clockAverage", engine: true, demo: 40, min: 1, max: 10000, pre: 2, tip: qsTr("How many clock readings are averaged. Raise it for a stream with an irregular clock.") }] }] },

        recording: { title: qsTr("Recording, Casting & Streaming Out"), body: [], more: [] },
        extensions: { title: qsTr("Add-ons & Scripts"), body: [], more: [] }
    })
    readonly property var langs: [["", qsTr("System language")], ["english", qsTr("English")], ["french", qsTr("French")], ["spanish", qsTr("Spanish")], ["german", qsTr("German")], ["italian", qsTr("Italian")], ["portuguese", qsTr("Portuguese")], ["dutch", qsTr("Dutch")], ["russian", qsTr("Russian")], ["arabic", qsTr("Arabic")], ["japanese", qsTr("Japanese")], ["chinese", qsTr("Chinese")], ["korean", qsTr("Korean")]]

    // --- ce qui est montré : sans les lignes impossibles, puis sans les sections et les pages vides ---
    function keep(sections, demo) {
        return sections.map(s => ({ title: s.title, pre: s.pre, rows: s.rows.filter(r => demo ? !r.extra : !r.off) })).filter(s => s.rows.length > 0)
    }
    readonly property var real: { var o = {}; for (var k in pages) o[k] = { title: pages[k].title, body: keep(pages[k].body, false), more: keep(pages[k].more, false) }; return o }
    readonly property var navShown: nav.filter(n => n[0] === "" || real[n[0]].body.length > 0)

    // recherche : tous les mots, dans le libellé, l'aide, la section ou le nom de la page
    function search(text) {
        var words = text.toLowerCase().split(/\s+/).filter(w => w !== ""), out = []
        if (!words.length) return out
        for (var n of nav) {
            if (n[0] === "") continue
            var hits = []
            for (var s of real[n[0]].body.concat(real[n[0]].more))
                for (var r of s.rows) { var hay = [r.text, r.tip || "", s.title, n[1], r.label || ""].join(" ").toLowerCase(); if (words.every(w => hay.indexOf(w) >= 0)) hits.push(r) }
            if (hits.length) out.push({ title: n[1], rows: hits })
        }
        return out
    }
}
