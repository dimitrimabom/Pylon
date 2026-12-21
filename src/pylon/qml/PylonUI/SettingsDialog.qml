import QtQuick
import Pylon

// Réglages : colonne de pages à gauche, contenu à droite (design « Settings - … »).
// Seules les pages dont les options agissent vraiment sont actives ; les autres sont grisées.
Rectangle {
    id: root
    property string page: "general"
    signal closed
    color: "#b3000000"          // fond assombri ; la fenêtre flotte au centre
    z: 140
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: root.closed() }
    Keys.onEscapePressed: root.closed()
    focus: visible

    // la fenêtre flottante : ~60 % de la largeur, ~78 % de la hauteur
    readonly property real panelW: Math.max(520, Math.min(900, root.width * 0.6))
    readonly property real panelH: Math.max(400, Math.min(720, root.height * 0.82))
    readonly property real k: panelW / 820
    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: root.panelW; height: root.panelH
        radius: 8; color: "#1c1c1c"; border.color: "#333333"; clip: true
        MouseArea { anchors.fill: parent }   // un clic dans la fenêtre ne la ferme pas

    Item {
        id: inner
        width: panel.width / root.k
        height: panel.height / root.k
        scale: root.k
        transformOrigin: Item.TopLeft

    readonly property var pages: [
        { group: "App" },
        { id: "general", label: "General", glyph: Glyphs.settings, ready: true },
        { id: "interface", label: "Interface", glyph: Glyphs.sidebar, ready: true },
        { id: "privacy", label: "Privacy", glyph: Glyphs.settings, ready: true },
        { id: "controls", label: "Controls", glyph: Glyphs.settings, ready: true },
        { group: "Media" },
        { id: "playback", label: "Playback", glyph: Glyphs.playFill, ready: true },
        { id: "video", label: "Video", glyph: Glyphs.videos, ready: true },
        { id: "audio", label: "Audio", glyph: Glyphs.audio, ready: true },
        { id: "subtitles", label: "Subtitles", glyph: Glyphs.subtitles, ready: true },
        { id: "library", label: "Library", glyph: Glyphs.folderBig, ready: true },
        { group: "System" },
        { id: "network", label: "Network", glyph: Glyphs.network, ready: true },
        { id: "performance", label: "Performance", glyph: Glyphs.settings, ready: true },
        { id: "recording", label: "Recording", glyph: Glyphs.settings, ready: false },
        { id: "extensions", label: "Extensions", glyph: Glyphs.settings, ready: false }
    ]
    readonly property var titles: ({ general: "Global Settings", interface: "Interface Settings", playback: "Playback Preferences", library: "Library Settings", privacy: "Privacy", controls: "Keyboard Shortcuts", video: "Video Settings", audio: "Audio Settings", network: "Network Settings", performance: "Performance", subtitles: "Subtitle Defaults" })

    // lignes de chaque page : section / seg / accent / choice / slider
    readonly property var content: ({
        general: [
            { sec: "Appearance" },
            { label: "Theme", type: "seg", key: "theme", opts: [["dark", "Dark"], ["light", "Light"], ["system", "System"]] },
            { label: "Accent color", type: "accent" }
        ],
        interface: [
            { sec: "Playback Controls" },
            { label: "Auto-hide the controls", type: "choice", key: "autohide", opts: [["fullscreen", "In fullscreen only"], ["always", "Always"], ["never", "Never"]] },
            { label: "Hide after", type: "slider", key: "hideAfter", min: 0, max: 10, unit: " s" }
        ],
        subtitles: [
            { sec: "Appearance (applies at next launch)" },
            { label: "Text color", type: "choice", key: "subColor", opts: [["#FFFFFF", "White"], ["#FFFF00", "Yellow"], ["#00FFFF", "Cyan"], ["#00FF00", "Green"]] },
            { label: "Font size", type: "choice", key: "subSize", opts: [[20, "Small"], [16, "Normal"], [12, "Large"], [9, "Larger"]] },
            { label: "Bold", type: "toggle", key: "subBold" }
        ],
        privacy: [
            { sec: "History" },
            { label: "Remember playback position", type: "toggle", key: "remember" },
            { label: "Clear watch history", type: "button", text: "Clear" }
        ],
        controls: [
            { sec: "Playback" },
            { label: "Play / pause", type: "info", text: "Space" },
            { label: "Seek back / forward 5 s", type: "info", text: "← / →" },
            { label: "Volume up / down", type: "info", text: "↑ / ↓" },
            { label: "Mute", type: "info", text: "M" },
            { label: "Fullscreen", type: "info", text: "F   (Esc to leave)" },
            { sec: "Windows and panels" },
            { label: "Open a file", type: "info", text: "Ctrl+O" },
            { label: "Open a stream or playlist", type: "info", text: "Ctrl+U" },
            { label: "Queue", type: "info", text: "Q" },
            { label: "Add a bookmark", type: "info", text: "Ctrl+B" },
            { label: "Light / dark theme", type: "info", text: "L" }
        ],
        video: [
            { sec: "Picture" },
            { label: "Aspect ratio", type: "choice", key: "aspect", opts: [["", "Original"], ["16:9", "16:9"], ["4:3", "4:3"], ["1:1", "1:1"], ["21:9", "21:9"]] }
        ],
        audio: [
            { sec: "Volume" },
            { label: "Volume at startup", type: "choice", key: "startVolume", opts: [[0.25, "25 %"], [0.5, "50 %"], [0.75, "75 %"], [1.0, "100 %"]] }
        ],
        network: [
            { sec: "Streaming (applies at next launch)" },
            { label: "Network buffer", type: "choice", key: "netCache", opts: [[500, "0.5 s"], [1000, "1 s"], [3000, "3 s"], [5000, "5 s"]] }
        ],
        performance: [
            { sec: "Decoding (applies at next launch)" },
            { label: "Hardware decoding", type: "choice", key: "hwdec", opts: [["any", "Automatic"], ["none", "Off (software)"]] }
        ],
        playback: [
            { sec: "Startup" },
            { label: "Start playing automatically", type: "toggle", key: "autoplay" },
            { label: "Resume where you left off", type: "choice", key: "resumeMode", opts: [["ask", "Ask me"], ["always", "Automatically"], ["never", "Never"]] },
            { label: "Default playback speed", type: "choice", key: "speed", opts: [[0.5, "0.5×"], [0.75, "0.75×"], [1.0, "1×"], [1.25, "1.25×"], [1.5, "1.5×"], [2.0, "2×"]] }
        ]
    })

    // ---- colonne gauche ----
    Rectangle {
        x: 0; y: 0; width: 160 * Theme.s; height: parent.height; color: "#1a1a1a"
        Rectangle {
            x: 6 * Theme.s; y: 6 * Theme.s; width: parent.width - 12 * Theme.s; height: 24 * Theme.s; radius: 4 * Theme.s; color: "#0e0e0e"
            Text { x: 33 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "Search"; color: "#555"; font.pixelSize: Theme.textPx(8.4) }
            Icon { x: 6 * Theme.s; anchors.verticalCenter: parent.verticalCenter; vw: 16; vh: 16; scale: 0.9; strokeWidth: 1.2; strokePath: Glyphs.search; color: "#777" }
        }
        Column {
            x: 5 * Theme.s; y: 42 * Theme.s; width: parent.width - 10 * Theme.s
            Repeater {
                model: inner.pages
                Item {
                    width: parent.width; height: modelData.group ? 26 * Theme.s : 29 * Theme.s
                    readonly property bool sel: modelData.id === root.page
                    Text { visible: !!modelData.group; x: 10 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                           text: modelData.group || ""; color: "#6c6c6c"; font.pixelSize: Theme.textPx(8) }
                    Rectangle {
                        visible: !modelData.group; anchors.fill: parent; anchors.margins: 1; radius: 4 * Theme.s
                        color: parent.sel ? "#2a2a2a" : (ma.containsMouse && modelData.ready ? "#222" : "transparent")
                        Icon { x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; vw: 16; vh: 16; scale: 0.95; strokeWidth: 1.1
                               strokePath: modelData.glyph || ""; color: parent.parent.sel ? Theme.accent : (modelData.ready ? "#8f8f8f" : "#4a4a4a") }
                        Text { x: 34 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: modelData.label || ""
                               color: modelData.ready ? (parent.parent.sel ? "#e0e0e0" : "#9a9a9a") : "#4a4a4a"; font.pixelSize: Theme.textPx(8.4) }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: if (modelData.ready) root.page = modelData.id }
                    }
                }
            }
        }
    }

    // ---- barre de titre + fermer ----
    Rectangle {
        x: 160 * Theme.s; y: 0; width: parent.width - x; height: 30 * Theme.s; color: "#0f0f0f"
        Text { x: 12 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: inner.titles[root.page] || ""; color: "#c8c8c8"; font.pixelSize: Theme.textPx(9) }
        IconButton { anchors.right: parent.right; anchors.rightMargin: 12 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                     vw: 8; vh: 8; strokePath: Glyphs.close; onClicked: root.closed() }
    }

    // ---- contenu ----
    Flickable {
        x: 160 * Theme.s; y: 30 * Theme.s; width: parent.width - x; height: parent.height - y
        contentHeight: col.height + 30 * Theme.s; clip: true
        Column {
            id: col
            x: 12 * Theme.s; y: 12 * Theme.s; width: parent.width - 24 * Theme.s; spacing: 0

            Repeater {
                model: root.page === "library" ? [] : (inner.content[root.page] || [])
                Item {
                    width: col.width; height: modelData.sec ? 30 * Theme.s : 32 * Theme.s
                    Text { visible: !!modelData.sec; anchors.verticalCenter: parent.verticalCenter; text: modelData.sec || ""; color: "#dcdcdc"; font.pixelSize: Theme.textPx(9.4) }
                    Text { visible: !modelData.sec; anchors.verticalCenter: parent.verticalCenter; text: modelData.label || ""; color: "#8f8f8f"; font.pixelSize: Theme.textPx(8.4) }

                    // segmenté (thème)
                    Row {
                        visible: modelData.type === "seg"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: modelData.type === "seg" ? modelData.opts : []
                            Rectangle {
                                readonly property bool sel: Settings.data[parent.parent.modelData ? parent.parent.modelData.key : "theme"] === modelData[0]
                                width: 76 * Theme.s; height: 22 * Theme.s; color: sel ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : "#151515"
                                border.color: "#0b0b0b"
                                Text { anchors.centerIn: parent; text: modelData[1]; color: parent.sel ? Theme.accent : "#8f8f8f"; font.pixelSize: Theme.textPx(8.2) }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("theme", modelData[0]) }
                            }
                        }
                    }
                    // couleurs
                    Row {
                        visible: modelData.type === "accent"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4 * Theme.s
                        Repeater {
                            model: Theme.accents
                            Rectangle {
                                readonly property bool sel: Qt.colorEqual(Theme.accent, modelData.value)
                                width: 22 * Theme.s; height: width; radius: 3 * Theme.s; color: "#0b0b0b"; border.color: sel ? Qt.lighter(modelData.value, 1.2) : "transparent"
                                Rectangle { anchors.centerIn: parent; width: 14 * Theme.s; height: width; radius: 2 * Theme.s; color: modelData.value }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("accent", modelData.value.toString()) }
                            }
                        }
                    }
                    // interrupteur
                    Rectangle {
                        id: tg
                        readonly property var row: modelData
                        visible: modelData.type === "toggle"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        width: 66 * Theme.s; height: 22 * Theme.s; radius: 3 * Theme.s; color: "#0e0e0e"; border.color: "#1a1a1a"
                        readonly property bool on: visible && Settings.data[row.key] === true
                        Rectangle { x: tg.on ? parent.width / 2 : 0; width: parent.width / 2; height: parent.height; radius: 3 * Theme.s
                                    color: tg.on ? Theme.accent : "#3a3a3a" }
                        Text { x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "ON"; visible: tg.on; color: Theme.accent; font.pixelSize: Theme.textPx(7.4) }
                        Text { anchors.right: parent.right; anchors.rightMargin: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "OFF"; visible: !tg.on; color: "#777"; font.pixelSize: Theme.textPx(7.4) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set(tg.row.key, !tg.on) }
                    }
                    // texte d'information (raccourcis)
                    Text { visible: modelData.type === "info"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                           text: modelData.text || ""; color: Theme.accent; font.pixelSize: Theme.textPx(8.2) }
                    // bouton
                    Rectangle {
                        id: btn
                        readonly property var row: modelData
                        visible: modelData.type === "button"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        width: 90 * Theme.s; height: 22 * Theme.s; radius: 3 * Theme.s; color: bma.containsMouse ? "#2a2a2a" : "#0e0e0e"; border.color: "#1a1a1a"
                        Text { anchors.centerIn: parent; text: btn.visible ? (btn.done ? "Done" : btn.row.text) : ""; color: "#c8c8c8"; font.pixelSize: Theme.textPx(8.2) }
                        property bool done: false
                        MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Library.clearHistory(); btn.done = true } }
                    }
                    // liste (clic = valeur suivante)
                    Rectangle {
                        id: choice
                        readonly property var row: modelData
                        visible: modelData.type === "choice"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        width: 160 * Theme.s; height: 22 * Theme.s; radius: 3 * Theme.s; color: "#0e0e0e"; border.color: "#1a1a1a"
                        Text { x: 9 * Theme.s; anchors.verticalCenter: parent.verticalCenter; color: "#c8c8c8"; font.pixelSize: Theme.textPx(8.2)
                               text: { if (!choice.visible) return ""; var r = choice.row; for (var i = 0; i < r.opts.length; i++) if (r.opts[i][0] === Settings.data[r.key]) return r.opts[i][1]; return "" } }
                        Text { anchors.right: parent.right; anchors.rightMargin: 9 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "⌄"; color: "#8f8f8f"; font.pixelSize: Theme.textPx(9) }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var o = choice.row.opts, cur = 0
                                for (var i = 0; i < o.length; i++) if (o[i][0] === Settings.data[choice.row.key]) cur = i
                                Settings.set(choice.row.key, o[(cur + 1) % o.length][0])
                            }
                        }
                    }
                    // curseur
                    Item {
                        id: sl
                        readonly property var row: modelData
                        visible: modelData.type === "slider"; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        width: 160 * Theme.s; height: 22 * Theme.s
                        readonly property real v: sl.visible ? Settings.data[sl.row.key] : 0
                        Rectangle { y: 7 * Theme.s; width: parent.width; height: 8 * Theme.s; radius: 3 * Theme.s; color: "#0b0b0b" }
                        Rectangle { y: 7 * Theme.s; width: parent.width * (sl.v - sl.row.min) / (sl.row.max - sl.row.min); height: 8 * Theme.s; radius: 3 * Theme.s; color: Theme.trackFill }
                        Rectangle { x: parent.width * (sl.v - sl.row.min) / (sl.row.max - sl.row.min) - width / 2; y: 3 * Theme.s; width: 5 * Theme.s; height: 16 * Theme.s; radius: 2 * Theme.s; color: Theme.accent }
                        Text { anchors.right: parent.left; anchors.rightMargin: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                               text: sl.v.toFixed(1) + (sl.row.unit || ""); color: "#c8c8c8"; font.pixelSize: Theme.textPx(8.2) }
                        MouseArea {
                            anchors.fill: parent
                            function setFrom(x) { var f = Math.max(0, Math.min(1, x / width)); Settings.set(sl.row.key, Math.round((sl.row.min + f * (sl.row.max - sl.row.min)) * 2) / 2) }
                            onPressed: (m) => setFrom(m.x)
                            onPositionChanged: (m) => setFrom(m.x)
                        }
                    }
                }
            }

            // page Bibliothèque : les dossiers suivis
            Item {
                visible: root.page === "library"; width: col.width; height: visible ? libCol.height + 40 * Theme.s : 0
                Text { text: "Media Folders"; color: "#dcdcdc"; font.pixelSize: Theme.textPx(9.4) }
                Column {
                    id: libCol; y: 26 * Theme.s; width: parent.width; spacing: 5 * Theme.s
                    Text { visible: Library.folders().length === 0; text: "No folder yet. Use “Add item” in the library."; color: "#6c6c6c"; font.pixelSize: Theme.textPx(8.2) }
                    Repeater {
                        model: root.page === "library" ? Library.folders() : []
                        Rectangle {
                            width: libCol.width; height: 24 * Theme.s; radius: 3 * Theme.s; color: "#0e0e0e"
                            Text { x: 9 * Theme.s; width: parent.width - 80 * Theme.s; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle
                                   text: modelData; color: "#c8c8c8"; font.pixelSize: Theme.textPx(8.2) }
                            Text { anchors.right: parent.right; anchors.rightMargin: 9 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "Remove"
                                   color: rm.containsMouse ? Theme.accent : "#8f8f8f"; font.pixelSize: Theme.textPx(8.2)
                                   MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                               onClicked: { Library.removeFolder(modelData); root.page = "general"; root.page = "library" } } }
                        }
                    }
                }
            }
        }
    }
}
}
}
