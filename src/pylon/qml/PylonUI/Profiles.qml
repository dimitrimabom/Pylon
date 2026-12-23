import QtQuick
import Pylon

// Profils : disposition des barres, couleur, thème et masquage des barres, sous un nom.
// Les trois premiers sont fournis et ne changent pas ; ceux de l'utilisateur gardent ce qu'il modifie pendant qu'ils sont actifs.
QtObject {
    id: root
    property BarInfo info
    readonly property var keys: ["layout", "accent", "theme", "autohide"]
    function bar(list) { return info.read(null, list) }
    readonly property var builtin: ({
        "Default": { layout: null, accent: "#38BDF8", theme: "dark", autohide: "fullscreen" },
        "Minimal": { layout: bar(["settings", "queue"]), accent: "#38BDF8", theme: "dark", autohide: "always" },
        "Everything": { layout: bar(["audio", "subs", "settings", "queue", "speed", "pip", "fullscreen", "bookmark"]), accent: "#38BDF8", theme: "dark", autohide: "never" }
    })
    readonly property var saved: Settings.data.profiles || {}
    function label(n) { return n === "Default" ? qsTr("Default") : n === "Minimal" ? qsTr("Minimal") : n === "Everything" ? qsTr("Everything") : n }
    readonly property string current: Settings.data.profile || "Default"
    function names() { return Object.keys(builtin).concat(Object.keys(saved)) }
    function own(n) { return saved[n] !== undefined && builtin[n] === undefined }
    function snapshot() { var p = {}; for (var k of keys) p[k] = Settings.data[k] === undefined ? null : Settings.data[k]; return p }
    function store(n, p) { var m = {}; for (var k in saved) m[k] = saved[k]; if (p) m[n] = p; else delete m[n]; Settings.set("profiles", m) }
    function keep() { if (own(current)) store(current, snapshot()) }
    function apply(n) {
        var p = builtin[n] || saved[n]
        if (!p) return
        if (n !== current) keep()
        Settings.set("bar", info.standard.lower.slice(5))
        Settings.set("layout", p.layout ? info.copy(p.layout) : p.bar ? bar(p.bar) : null)      // `bar` : profil d'avant la personnalisation
        for (var k of keys) if (k !== "layout" && p[k]) Settings.set(k, p[k])
        Settings.set("profile", n)
    }
    function create(n) {
        n = n.trim()
        if (n === "" || names().indexOf(n) >= 0) return
        keep(); store(n, snapshot()); Settings.set("profile", n)
    }
    function remove(n) { if (!own(n)) return; if (current === n) Settings.set("profile", "Default"); store(n, null) }
    // nouvelle disposition ; un profil fourni ne change pas : elle va dans « Custom »
    function setLayout(l) {
        Settings.set("bar", info.standard.lower.slice(5)); Settings.set("layout", l)
        if (own(current)) { keep(); return }
        var n = qsTr("Custom"), i = 2
        while (names().indexOf(n) >= 0) n = qsTr("Custom") + " " + i++
        create(n)
    }
}
