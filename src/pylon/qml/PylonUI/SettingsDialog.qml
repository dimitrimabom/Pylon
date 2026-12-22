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
    onVisibleChanged: if (visible) openAnim.restart()
    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: root; property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
        NumberAnimation { target: panel; property: "scale"; from: 0.96; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }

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
        { id: "general", label: "General", glyph: Glyphs.sliders, ready: true },
        { id: "interface", label: "Interface", glyph: Glyphs.sidebar, ready: true },
        { id: "privacy", label: "Privacy", glyph: Glyphs.shield, ready: true },
        { id: "controls", label: "Controls", glyph: Glyphs.keyboard, ready: true },
        { id: "customize", label: "Customize", glyph: Glyphs.palette, ready: true },
        { id: "profiles", label: "Profiles", glyph: Glyphs.person, ready: true },
        { group: "Media" },
        { id: "playback", label: "Playback", glyph: Glyphs.playFill, ready: true },
        { id: "video", label: "Video", glyph: Glyphs.videos, ready: true },
        { id: "audio", label: "Audio", glyph: Glyphs.audio, ready: true },
        { id: "subtitles", label: "Subtitles", glyph: Glyphs.subtitles, ready: true },
        { id: "library", label: "Library", glyph: Glyphs.folderBig, ready: true },
        { group: "System" },
        { id: "network", label: "Network", glyph: Glyphs.network, ready: true },
        { id: "performance", label: "Performance", glyph: Glyphs.gauge, ready: true },
        { id: "recording", label: "Recording", glyph: Glyphs.record, ready: false },
        { id: "extensions", label: "Extensions", glyph: Glyphs.puzzle, ready: false }
    ]
    readonly property var titles: ({ general: "Global Settings", interface: "Interface Settings", playback: "Playback Preferences", library: "Library Settings", privacy: "Privacy", controls: "Keyboard Shortcuts", customize: "Customize the Control Bar", profiles: "Profiles", video: "Video Settings", audio: "Audio Settings", network: "Network Settings", performance: "Performance", subtitles: "Subtitle Defaults" })

    // lignes de chaque page : section / seg / accent / choice / slider
    readonly property var content: ({
        general: [
            { sec: "Appearance" },
            { label: "Theme", type: "seg", key: "theme", opts: [["dark", "Dark"], ["light", "Light"], ["system", "System"]] },
            { label: "Accent color", type: "accent" }
        ],
        interface: [
            { sec: "Playback Controls" },
            { hint: "When the bars over the video fade away.", label: "Auto-hide the controls", type: "choice", key: "autohide", opts: [["fullscreen", "In fullscreen only"], ["always", "Always"], ["never", "Never"]] },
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
            { hint: "Pylon keeps where you stopped in each video. Nothing leaves your computer.", label: "Remember playback position", type: "toggle", key: "remember" },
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
            { label: "Light / dark theme", type: "info", text: "L" },
            { sec: "Familiar from VLC" },
            { label: "Next / previous in the queue", type: "info", text: "N / P" },
            { label: "Stop", type: "info", text: "S" },
            { label: "Jump 3 s / 10 s / 1 min", type: "info", text: "Shift / Alt / Ctrl + ← →" },
            { label: "Next frame", type: "info", text: "E" },
            { label: "Subtitle track / audio track", type: "info", text: "V / B" },
            { label: "Subtitle delay − / +", type: "info", text: "G / H" },
            { label: "Audio delay − / +", type: "info", text: "J / K" },
            { label: "Aspect ratio", type: "info", text: "A" },
            { label: "Speed − / normal / +", type: "info", text: "−  /  =  /  +" },
            { label: "Show elapsed time", type: "info", text: "T" }
        ],
        video: [
            { sec: "Picture" },
            { label: "Aspect ratio", type: "choice", key: "aspect", opts: [["", "Original"], ["16:9", "16:9"], ["4:3", "4:3"], ["1:1", "1:1"], ["21:9", "21:9"]] }
        ],
        audio: [
            { sec: "Volume" },
            { label: "Volume at startup", type: "choice", key: "startVolume", opts: [[0.25, "25 %"], [0.5, "50 %"], [0.75, "75 %"], [1.0, "100 %"], [1.5, "150 %"], [2.0, "200 %"]] }
        ],
        network: [
            { sec: "Streaming (applies at next launch)" },
            { hint: "Longer means fewer interruptions on a weak connection, but playback starts later.", label: "Network buffer", type: "choice", key: "netCache", opts: [[500, "0.5 s"], [1000, "1 s"], [3000, "3 s"], [5000, "5 s"]] }
        ],
        performance: [
            { sec: "Decoding (applies at next launch)" },
            { label: "Hardware-accelerated decoding", type: "choice", key: "hwdec", opts: [["any", "Automatic"], ["none", "Off (software)"]], hint: "Uses your graphics card to decode video. Turn it off if you see green or broken pictures." },
            { label: "Decoding threads", type: "choice", key: "perfThreads", opts: [[0, "Automatic"], [1, "1"], [2, "2"], [4, "4"], [8, "8"]], hint: "How many processor cores decode the video. Automatic is right for almost everyone." },
            { label: "Skip the loop filter", type: "choice", key: "perfLoop", opts: [[0, "Never"], [1, "Non-reference frames"], [4, "Always"]], hint: "Makes heavy H.264 videos lighter on a slow computer, at the cost of a little picture quality." },
            { sec: "Smooth playback" },
            { label: "Drop frames when the system can't keep up", type: "toggle", key: "perfDrop", hint: "Keeps sound and picture in sync on a slow computer by skipping late frames." },
            { label: "High process priority", type: "toggle", key: "perfPriority", hint: "Asks Windows to give Pylon more processor time. Other programs may slow down." },
            { sec: "Cache (applies at next launch)" },
            { label: "File cache", type: "choice", key: "fileCache", opts: [[300, "0.3 s"], [1000, "1 s"], [3000, "3 s"]], hint: "How much of a local file is read ahead. Raise it for files on a slow disk or a network drive." }
        ],
        playback: [
            { sec: "Startup" },
            { label: "Start playing automatically", type: "toggle", key: "autoplay" },
            { hint: "What to do when you open a video you already watched part of.", label: "Resume where you left off", type: "choice", key: "resumeMode", opts: [["ask", "Ask me"], ["always", "Automatically"], ["never", "Never"]] },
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
                model: ["library", "customize", "profiles"].indexOf(root.page) >= 0 ? [] : (inner.content[root.page] || [])
                Item {
                    width: col.width; height: modelData.sec ? 30 * Theme.s : 32 * Theme.s
                    Text { visible: !!modelData.sec; anchors.verticalCenter: parent.verticalCenter; text: modelData.sec || ""; color: "#dcdcdc"; font.pixelSize: Theme.textPx(9.4) }
                    Text { id: lbl; visible: !modelData.sec; anchors.verticalCenter: parent.verticalCenter; text: modelData.label || ""; color: "#8f8f8f"; font.pixelSize: Theme.textPx(8.4) }
                    // icône ⓘ : explication au survol
                    Rectangle {
                        visible: !!modelData.hint; x: lbl.width + 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                        width: 13 * Theme.s; height: width; radius: width / 2; color: "transparent"; border.width: 1; border.color: hi.containsMouse ? Theme.accent : "#666"
                        Text { anchors.centerIn: parent; text: "i"; color: hi.containsMouse ? Theme.accent : "#888"; font.pixelSize: Theme.textPx(7.2); font.bold: true }
                        MouseArea { id: hi; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true }
                        Rectangle {
                            visible: hi.containsMouse; z: 20; x: -8 * Theme.s; y: 18 * Theme.s; width: Math.min(260 * Theme.s, hint.implicitWidth + 16 * Theme.s); height: hint.implicitHeight + 12 * Theme.s
                            radius: 4 * Theme.s; color: "#242424"; border.color: "#3a3a3a"
                            Text { id: hint; x: 8 * Theme.s; y: 6 * Theme.s; width: parent.width - 16 * Theme.s; wrapMode: Text.WordWrap; text: modelData.hint || ""; color: "#d0d0d0"; font.pixelSize: Theme.textPx(7.8) }
                        }
                    }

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
                                if (dd.visible && dd.row === choice.row) { dd.visible = false; return }
                                var p = choice.mapToItem(inner, 0, choice.height + 2 * Theme.s)
                                dd.row = choice.row; dd.ax = p.x; dd.ay = p.y; dd.aw = choice.width
                                dd.visible = true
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

            // page Personnalisation : boutons de la barre (cocher, réordonner)
            Item {
                id: cust
                visible: root.page === "customize"; width: col.width; height: visible ? 40 * Theme.s + 8 * 29 * Theme.s : 0
                readonly property var all: [["audio", "Audio tracks"], ["subs", "Subtitles"], ["settings", "Side panel"], ["queue", "Queue"],
                                            ["speed", "Playback speed"], ["pip", "Picture in picture"], ["fullscreen", "Fullscreen"], ["bookmark", "Add bookmark"]]
                readonly property var bar: Settings.data.bar
                function label(id) { for (var i = 0; i < all.length; i++) if (all[i][0] === id) return all[i][1]; return id }
                // d'abord les boutons actifs (dans l'ordre), puis les autres
                readonly property var order: { var o = bar.slice(); for (var i = 0; i < all.length; i++) if (o.indexOf(all[i][0]) < 0) o.push(all[i][0]); return o }
                function toggle(id) { var b = bar.slice(), i = b.indexOf(id); if (i >= 0) b.splice(i, 1); else b.push(id); Settings.set("bar", b) }
                function move(id, d) { var b = bar.slice(), i = b.indexOf(id), j = i + d; if (i < 0 || j < 0 || j >= b.length) return; b.splice(j, 0, b.splice(i, 1)[0]); Settings.set("bar", b) }
                Text { text: "Buttons on the right of the control bar"; color: "#dcdcdc"; font.pixelSize: Theme.textPx(9.4) }
                Column {
                    y: 26 * Theme.s; width: parent.width; spacing: 2 * Theme.s
                    Repeater {
                        model: cust.order
                        Rectangle {
                            readonly property bool on: cust.bar.indexOf(modelData) >= 0
                            width: parent.width; height: 27 * Theme.s; radius: 3 * Theme.s; color: "#0e0e0e"
                            Rectangle { x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; width: 14 * Theme.s; height: width; radius: 3 * Theme.s
                                        color: parent.on ? Theme.accent : "#262626"
                                        Text { anchors.centerIn: parent; visible: parent.parent.on; text: "✓"; color: "#0b1620"; font.pixelSize: Theme.textPx(8) }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cust.toggle(modelData) } }
                            Text { x: 32 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: cust.label(modelData); color: parent.on ? "#d0d0d0" : "#6c6c6c"; font.pixelSize: Theme.textPx(8.2) }
                            Row {
                                visible: parent.on; anchors.right: parent.right; anchors.rightMargin: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; spacing: 10 * Theme.s
                                Text { text: "▲"; color: "#8f8f8f"; font.pixelSize: Theme.textPx(8.4); MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: cust.move(modelData, -1) } }
                                Text { text: "▼"; color: "#8f8f8f"; font.pixelSize: Theme.textPx(8.4); MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: cust.move(modelData, 1) } }
                            }
                        }
                    }
                }
            }

            // page Profils : préréglages intégrés + profils enregistrés
            Item {
                id: prof
                visible: root.page === "profiles"; width: col.width; height: visible ? pcol.height + 40 * Theme.s : 0
                readonly property var builtin: ({
                    "Default": { bar: ["audio", "subs", "settings", "queue"], accent: "#38BDF8", theme: "dark", autohide: "fullscreen" },
                    "Minimal": { bar: ["settings", "queue"], accent: "#38BDF8", theme: "dark", autohide: "always" },
                    "Everything": { bar: ["audio", "subs", "settings", "queue", "speed", "pip", "fullscreen", "bookmark"], accent: "#38BDF8", theme: "dark", autohide: "never" }
                })
                readonly property var saved: Settings.data.profiles
                function names() { return Object.keys(builtin).concat(Object.keys(saved)) }
                function get(n) { return builtin[n] || saved[n] }
                function apply(n) { var p = get(n); if (!p) return; for (var k in p) Settings.set(k, p[k]) }
                function saveCurrent(n) {
                    n = n.trim(); if (n === "" || builtin[n]) return
                    var m = {}; for (var k in saved) m[k] = saved[k]
                    m[n] = { bar: Settings.data.bar, accent: Settings.data.accent, theme: Settings.data.theme, autohide: Settings.data.autohide }
                    Settings.set("profiles", m)
                }
                function remove(n) { var m = {}; for (var k in saved) if (k !== n) m[k] = saved[k]; Settings.set("profiles", m) }
                Text { text: "Click a profile to apply it"; color: "#dcdcdc"; font.pixelSize: Theme.textPx(9.4) }
                Column {
                    id: pcol; y: 26 * Theme.s; width: parent.width; spacing: 3 * Theme.s
                    Repeater {
                        model: prof.names()
                        Rectangle {
                            width: pcol.width; height: 26 * Theme.s; radius: 3 * Theme.s; color: pma.containsMouse ? "#222" : "#0e0e0e"
                            Text { x: 10 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: modelData; color: "#d0d0d0"; font.pixelSize: Theme.textPx(8.4) }
                            Text { anchors.right: parent.right; anchors.rightMargin: 10 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                                   text: prof.builtin[modelData] ? "built-in" : "Delete"; color: prof.builtin[modelData] ? "#555" : "#8f8f8f"; font.pixelSize: Theme.textPx(8)
                                   MouseArea { anchors.fill: parent; enabled: !prof.builtin[modelData]; cursorShape: Qt.PointingHandCursor; onClicked: prof.remove(modelData) } }
                            MouseArea { id: pma; anchors.fill: parent; anchors.rightMargin: 60 * Theme.s; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: prof.apply(modelData) }
                        }
                    }
                    Item { width: 1; height: 8 * Theme.s }
                    Row {
                        spacing: 6 * Theme.s
                        Rectangle {
                            width: pcol.width - 120 * Theme.s; height: 24 * Theme.s; radius: 3 * Theme.s; color: "#0e0e0e"; border.color: pname.activeFocus ? Theme.accent : "#1a1a1a"
                            TextInput { id: pname; x: 8 * Theme.s; width: parent.width - 16 * Theme.s; anchors.verticalCenter: parent.verticalCenter; clip: true; color: "#d8d8d8"; font.pixelSize: Theme.textPx(8.2)
                                        onAccepted: { prof.saveCurrent(text); text = "" }
                                        Text { visible: !pname.text; text: "Name for the current setup"; color: "#555"; font: pname.font } }
                        }
                        Rectangle {
                            width: 108 * Theme.s; height: 24 * Theme.s; radius: 3 * Theme.s; color: Theme.accent
                            Text { anchors.centerIn: parent; text: "Save current"; color: "#0b1620"; font.pixelSize: Theme.textPx(8.2) }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { prof.saveCurrent(pname.text); pname.text = "" } }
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

    // ---- liste déroulante partagée (par-dessus le contenu) ----
    MouseArea { anchors.fill: parent; visible: dd.visible; z: 49; onClicked: dd.visible = false }
    Rectangle {
        id: dd
        property var row: null
        property real ax: 0
        property real ay: 0
        property real aw: 160 * Theme.s
        visible: false; z: 50
        x: ax; y: Math.min(ay, inner.height - height - 6 * Theme.s); width: aw
        height: (row ? row.opts.length : 0) * 24 * Theme.s + 6 * Theme.s
        radius: 4 * Theme.s; color: "#141414"; border.color: "#3a3a3a"
        Column {
            x: 3 * Theme.s; y: 3 * Theme.s; width: parent.width - 6 * Theme.s
            Repeater {
                model: dd.row ? dd.row.opts : []
                Rectangle {
                    readonly property bool cur: dd.row && Settings.data[dd.row.key] === modelData[0]
                    width: parent.width; height: 24 * Theme.s; radius: 3 * Theme.s
                    color: oma.containsMouse ? "#2a2a2a" : (cur ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18) : "transparent")
                    Text { x: 9 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: modelData[1]
                           color: parent.cur ? Theme.accent : "#d0d0d0"; font.pixelSize: Theme.textPx(8.2) }
                    MouseArea { id: oma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { Settings.set(dd.row.key, modelData[0]); dd.visible = false } }
                }
            }
        }
    }
    Connections { target: root; function onPageChanged() { dd.visible = false } }
}
}
}
