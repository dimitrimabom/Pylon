import QtQuick
import QtQuick.Window
import Pylon
import PylonUI

// Page de démonstration des composants (python main.py --demo <planche>). Les planches « settings, menu, dropdown, network » reprennent la disposition d'une image du design, pour outils/compare.py ;
// boards liste les panneaux de droite ; « all » montre tout, avec les états que le design ne montre pas.
Window {
    id: win
    readonly property var sizes: ({ settings: [1048, 865], fx_essential: [400, 821], fx_compressor: [400, 821], fx_spatializer: [400, 821], fx_widener: [400, 821], fx_colors: [400, 888], fx_crop: [400, 821], fx_bands: [400, 1623],

                                    menu: [405, 615], dropdown: [406, 369], network: [1048, 631], player: [1920, 1080], waveform: [1920, 54], timeline: [1920, 54], context: [292, 683], all: [1920, 1080] })
    readonly property var setPage: demoBoard.indexOf("set:") === 0 ? demoBoard.split(":") : []      // set:page[:défilement] : une page des réglages
    readonly property int obPage: demoBoard.indexOf("onboarding:") === 0 ? Number(demoBoard.split(":")[1]) : -1                 // onboarding:0 à 2 : premier lancement
    readonly property var size0: obPage >= 0 ? [1090, 759] : setPage.length ? sizes.settings : demoBoard.indexOf("customize:") === 0 ? sizes.player : sizes[demoBoard] || (boards[demoBoard] ? [400, boards[demoBoard][0] === "tracks" ? 524 : 946] : sizes.all)
    width: size0[0] * Theme.s; height: size0[1] * Theme.s
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: demoBoard === "all" ? Theme.libBg : "#000000"
    title: "Pylon : composants"
    Binding { target: Theme; property: "accent"; value: demoAccent }
    Binding { target: Theme; property: "light"; value: demoLight }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }
    DragHandler { target: null; onActiveChanged: if (active) win.startSystemMove() }

    Rectangle { anchors.fill: parent; color: win.color }   // la capture ne prend pas le fond de la fenêtre
    Loader {
        anchors.fill: parent
        sourceComponent: win.obPage >= 0 ? obBoard : win.setPage.length ? setBoard : demoBoard.indexOf("customize:") === 0 ? customize : ({ settings: settings, menu: menu, fx_essential: fold, fx_compressor: fold, fx_spatializer: fold, fx_widener: fold, fx_colors: foldVideo, fx_crop: foldVideo, fx_bands: foldAudio,
                            dropdown: dropdown, network: network, player: player, waveform: waveform, timeline: timeline, context: context })[demoBoard] || (win.boards[demoBoard] ? panel : all)
    }
    Timer {
        running: shotPath !== ""; interval: 1200
        onTriggered: win.contentItem.grabToImage((r) => { r.saveToFile(shotPath); console.log("capture: " + shotPath + " " + win.width + "x" + win.height); Qt.quit() })
    }

    // ligne « libellé … réglage », libellé et réglage centrés sur `cy`
    component Line: Item {
        id: line
        property real cy: 0
        property real cx: 24
        property string label: ""
        property string tip: ""
        property color labelColor: Theme.textDim
        property real rightEdge: 380
        default property alias control: slot.data
        PText { id: lab; x: line.cx * Theme.s; y: Math.round(line.cy * Theme.s - height / 2); text: line.label; color: line.labelColor }
        PInfoTip { visible: line.tip !== ""; text: line.tip; x: lab.x + lab.width + 11 * Theme.s; y: Math.round(line.cy * Theme.s - height / 2) }
        Item { id: slot; x: line.rightEdge * Theme.s - childrenRect.width; y: line.cy * Theme.s - childrenRect.height / 2; width: childrenRect.width; height: childrenRect.height }
    }
    component Head: PText { property real cy: 0; y: Math.round(cy * Theme.s - height / 2); font.pixelSize: Theme.fontTitle; font.weight: Font.Medium; color: Theme.heading }

    Component { id: obBoard; Onboarding { showcase: true; step: win.obPage } }
    Component {
        id: setBoard
        Item { SettingsDialog { id: sd; visible: true; x: 0; y: 0; dim: false; enter: null; exit: null; showcase: true
                                Component.onCompleted: { page = win.setPage[1]; more = ["performance"].indexOf(page) >= 0 || win.setPage[2] === "more" }
                                Timer { running: Number(win.setPage[2]) > 0; interval: 300; onTriggered: sd.scroll = Number(win.setPage[2]) } } }
    }
    // --- reglages/settings_global.png ---
    Component {
        id: settings
        Item {
            PDialog {
                id: dlg
                visible: true; x: 0; y: 0; width: 1048 * Theme.s; height: 865 * Theme.s
                title: "Global Settings"; titleX: 240 * Theme.s; titleSize: Theme.fontTitle; titleColor: Theme.heading; closeMargin: 18 * Theme.s
                buttons: false; fill: Theme.panelBg; dim: false; enter: null; exit: null
                PTextField { x: 8 * Theme.s; y: 8 * Theme.s; width: 200 * Theme.s; height: 34 * Theme.s; bordered: false; fill: Theme.field; icon: "search"; inset: 42 * Theme.s; placeholder: "Search" }
                Rectangle { y: 50 * Theme.s; width: 216 * Theme.s; height: 815 * Theme.s; bottomLeftRadius: 12 * Theme.s; color: Theme.panelFootBg }
                Rectangle {
                    x: 8 * Theme.s; y: 58 * Theme.s; width: 200 * Theme.s; height: 799 * Theme.s; radius: Theme.radius; color: Theme.sheet
                    Repeater {
                        model: [["App", "", 81], ["General", "preferences", 125], ["Interface", "interface", 173], ["Privacy", "privacy", 221], ["Controls", "hotkeys", 269],
                                ["Media", "", 314], ["Playback", "playback", 358], ["Video", "video", 406], ["Audio", "audio", 454], ["Subtitles", "subtitles", 502], ["Library", "folder", 550],
                                ["System", "", 595], ["Network", "streaming", 639], ["Performance", "preferences", 687], ["Recording", "record", 735], ["Extensions", "plugins", 783]]
                        delegate: Item {
                            required property var modelData
                            required property int index
                            y: (modelData[2] - 58) * Theme.s
                            Rectangle { visible: index === 1; x: 6 * Theme.s; y: -20 * Theme.s; width: 188 * Theme.s; height: 40 * Theme.s; radius: Theme.radiusInner; color: Theme.navActive }
                            SvgIcon { x: 14 * Theme.s; y: -12 * Theme.s; name: modelData[1] === "" ? "" : modelData[1] + (index === 1 ? "_active" : "") }
                            PText { x: (modelData[1] === "" ? 16 : 50) * Theme.s; y: Math.round(-height / 2); text: modelData[0]; color: modelData[1] === "" ? Theme.textDim : (index === 1 ? Theme.textActive : Theme.text) }
                        }
                    }
                }
                Head { x: 240 * Theme.s; cy: 89; text: "Appearance"; color: Theme.title }
                Line { cx: 240; rightEdge: 1024; cy: 132; label: "Interface language"; labelColor: Theme.text; PDropdown { options: [["en", "English"]]; value: "en" } }
                Line { cx: 240; rightEdge: 1024; cy: 178; label: "Theme"; labelColor: Theme.text; PSegmented { options: [["d", "Dark"], ["l", "Light"], ["s", "System"]]; value: "d" } }
                Line { cx: 240; rightEdge: 1024; cy: 224; label: "Accent color"; labelColor: Theme.text; PSwatches { colors: Theme.accents.slice(0, 9) } }
                Head { x: 240 * Theme.s; cy: 286; text: "Startup"; color: Theme.title }
                Line { cx: 240; rightEdge: 1024; cy: 327; label: "Show confirmation and error dialogs"; tip: "."; labelColor: Theme.text; PToggle {} }
                Line { cx: 240; rightEdge: 1024; cy: 369; label: "Check for updates automatically"; tip: "."; labelColor: Theme.text; PToggle {} }
                Head { x: 240 * Theme.s; cy: 429; text: "Diagnostics"; color: Theme.title }
                Line { cx: 240; rightEdge: 1024; cy: 470; label: "Developer mode"; tip: "."; labelColor: Theme.text; PToggle {} }
                Line { cx: 240; rightEdge: 1024; cy: 512; label: "Save a log"; tip: "."; labelColor: Theme.text; PToggle { checked: true } }
                Line { cx: 240; rightEdge: 914; cy: 556; label: "Log file"; tip: "."; labelColor: Theme.text; PTextField { width: 210 * Theme.s } }
                PButton { x: 924 * Theme.s; y: 540 * Theme.s; text: "Browse" }
                Line { cx: 240; rightEdge: 1024; cy: 602; label: "Log details"; tip: "."; labelColor: Theme.text; PDropdown { options: [["e", "Errors only"]]; value: "e" } }
                PButton { x: 240 * Theme.s; y: 645 * Theme.s; width: 784 * Theme.s; height: 38 * Theme.s; kind: "wide"; text: "Advanced Options"; trailingIcon: "chevron_right" }
            }
        }
    }

    // --- panneaux de droite, seuls, avec les valeurs du design ---
    readonly property var boards: ({
        playback: ["settings", "playback"], video_settings: ["settings", "vset"], audio_settings: ["settings", "aset"], subtitle_settings: ["settings", "sset"],
        video: ["tracks", "video"], audio: ["tracks", "audio"], subtitles: ["tracks", "subs"], queue: ["lists", "queue"], bookmarks: ["lists", "bookmarks"], chapters: ["lists", "chapters"], preset: ["settings", "vset"] })
    readonly property var names: ["The Wand_S01E11.mp4", "The Wand_S01E12.mp4", "The Wand_S01E13.mp4", "The Wand_S01E14.mp4"]
    Component {
        id: panel
        SidePanel {
            showcase: true
            open: true
            Component.onCompleted: {
                group = win.boards[demoBoard][0]; tab = win.boards[demoBoard][1]
                tracks = [{ id: -1, name: "None", external: false, current: false }, { id: 1, name: tab === "video" ? "Track 1" : "English", external: false, current: tab !== "audio" }].concat(tab === "video" ? [] : [{ id: 3, name: "Japanese", external: false, current: tab === "audio" }]).concat(tab === "subs" ? [{ id: 2, name: "The_Wand_S01_EN.srt", external: true, current: false }] : [])
                devices = [{ id: "", name: "Speakers", current: false }, { id: "a", name: "Headphones", current: true }]
                queue = win.names.map((n, i) => ["", n, false, [1386, 1458, 1500, 1355][i]])
                bookmarks = [[1, 42.0231, "DON’T BLINK 1"], [2, 44.1251, "DON’T BLINK 2"]]
                chapters = [["Winter", 135], ["Spring", 1785], ["Summer", 3090], ["Fall", 4430], ["Winter (5 Years Later)", 6250]]
                if (demoBoard === "preset") openPresets()
            }
        }
    }
    component Fold: Item { id: fd; property alias rows: b.rows
        FxSection { y: 20 * Theme.s }
        FxSection { id: b; y: 88 * Theme.s; open: true; showcase: true } }
    Component { id: fold; Fold { rows: ({ fx_essential: Fx.essential, fx_compressor: Fx.compressor, fx_spatializer: Fx.spatializer, fx_widener: Fx.widener })[demoBoard] } }
    // sections qui ne sont pas de simples listes de curseurs : on montre le panneau ouvert, calé sur l'image du design
    Component { id: foldVideo; Item { clip: true; VideoPanel { id: vp; showcase: true; expand: true; readonly property Item sec: { var f = children.filter(c => c.bodyHeight !== undefined); return f[demoBoard === "fx_colors" ? 1 : 2] } y: 88 * Theme.s - sec.y } } }
    Component { id: foldAudio; Item { clip: true; AudioPanel { showcase: true; expand: true; readonly property Item sec: children.filter(c => c.bodyHeight !== undefined)[0]; y: 88 * Theme.s - sec.y } } }

    // --- menus/main_menu.png ---
    readonly property var mainItems: [
        { id: 1, text: "Open File(s)", icon: "file_duo", key: "Ctrl + O" }, { id: 2, text: "Open Folder", icon: "folder_duo", key: "Ctrl + F" },
        { id: 3, text: "Open Disc", icon: "disc_duo", key: "Ctrl + D" }, { id: 4, text: "Open Capture Device", icon: "capture_device_duo", key: "Ctrl + C" },
        { id: 5, text: "Convert", icon: "swap_duo", key: "Ctrl + R" }, { id: 6, text: "Open Recent", icon: "recent_duo", sub: true }, { sep: true },
        { id: 7, text: "Profile (Movies)", icon: "profile_duo", sub: true }, { id: 8, text: "Keyboard Shortcuts", icon: "hotkeys_duo" },
        { id: 9, text: "Customize Player", icon: "paint_duo" }, { id: 10, text: "Open Network Stream", icon: "streaming_duo", key: "Ctrl + N" },
        { id: 11, text: "Settings", icon: "settings_duo", key: "Ctrl + P" }, { id: 12, text: "About Pylon", icon: "info_duo", key: "Shift + F1" }]
    Component { id: menu; Item { PMenu { visible: true; x: 15 * Theme.s; y: 7 * Theme.s; items: win.mainItems; enter: null; closePolicy: PMenu.NoAutoClose } } }

    // --- lecteur : ecrans/player_6 (barres et cadre), barre/waveform, barre/sub_timeline, menus/right_click_menu ---
    readonly property var demoWave: { var w = [], h = [1, 2, 3, 2, 3, 1, 2, 3, 3, 1, 7, 6, 5, 7, 6, 5, 7, 3, 7, 7, 4, 7, 1, 7, 3]; for (var i = 0; i < 246; i++) w.push(h[i % h.length] / 7); return w }
    Component {
        id: player
        Rectangle {
            id: pl
            color: Theme.windowBg
            property string over: ""
            Rectangle { x: 10 * Theme.s; y: 41 * Theme.s; width: parent.width - 20 * Theme.s; height: parent.height - 95 * Theme.s; radius: Theme.radiusPanel; color: Theme.stageBg }
            TitleBar { width: parent.width; info: BarInfo { title: "VLC Media Player" } }
            ControlBar { width: parent.width; anchors.bottom: parent.bottom; info: BarInfo { durationSec: 1540; position: 0.0734; timeText: "00:02:10"; volume: demoLight ? 0.595 : 0.371 } }
        }
    }
    // --- ecrans/player_customize, _1 à _8 : les étapes de l'exemple (customize:0 à customize:8) ---
    Component {
        id: customize
        Rectangle {
            id: cz
            readonly property int n: Number(demoBoard.split(":")[1] || 0)
            readonly property var tops: ["menu", "sidebar", "divider", "folder"]
            readonly property var ends: ["minimize", "maximize"]
            readonly property var steps: {
                var tail = ["volume", "audio", "subs", "settings", "queue"], mid = ["prev", "play", "next"]
                var t0 = tops.concat("spacer", "title", "spacer", ends, "fullscreen", "close"), t3 = tops.concat("spacer", "spacer", ends, "fullscreen", "close")
                var t4 = ["spacer", "spacer"].concat(ends, "fullscreen", "close"), t5 = ["spacer", "spacer"].concat(ends, "close"), full = tail.concat("fullscreen")
                return [[t0, [], mid.concat("seek", tail)], [t0, ["seek"], mid.concat("spacer", tail)], [t0, ["seek"], ["spacer"].concat(mid, "spacer", tail)],
                        [t3, ["seek"], ["title", "spacer"].concat(mid, "spacer", tail)], [t4, ["seek"], tops.concat("title", "spacer", mid, "spacer", tail)],
                        [t5, ["seek"], tops.concat("title", "spacer", mid, "spacer", full)], [t5, ["seek"], tops.concat("title", "favorite", "spacer", mid, "spacer", full)],
                        [t5, ["seek"], tops.concat("title", "favorite", "spacer", mid, "spacer", full)], [t5, ["seek"], tops.concat("title", "spacer", mid, "spacer", full)]][n]
            }
            color: Theme.windowBg
            Rectangle { x: cz.n === 7 ? 10 * Theme.s : 0; y: (cz.n === 7 ? 41 : 40) * Theme.s; width: parent.width - 2 * x; height: 972 * Theme.s - y; radius: cz.n === 7 ? Theme.radiusPanel : 0; color: cz.n === 5 || cz.n === 6 ? Theme.windowBg : Theme.stageBg
                        Rectangle { y: 785 * Theme.s - parent.y; width: parent.width; height: parent.height - y; radius: parent.radius; topLeftRadius: 0; topRightRadius: 0; color: Theme.ground; visible: cz.n !== 5 && cz.n !== 6 } }
            BarInfo { id: czInfo; durationSec: 1540; position: cz.n === 0 ? 0.0734 : 0.1085; timeText: "00:02:10"; volume: 0.371; title: "The Wand S01E11"; folderName: "S01"; sidebarOpen: cz.n === 8
                      layout: ({ top: cz.steps[0], upper: cz.steps[1], lower: cz.steps[2] }) }
            TitleBar { id: czTop; width: parent.width; height: 40 * Theme.s; info: czInfo; editor: czEdit }
            ControlBar { id: czBar; width: parent.width; anchors.bottom: parent.bottom; info: czInfo; editor: czEdit; lined: cz.n !== 7 }
            CustomizePlayer { id: czEdit; anchors.fill: parent; visible: cz.n < 7; info: czInfo; rows: [czTop.row, czBar.upperRow, czBar.row]; showcase: true; Component.onCompleted: if (cz.n < 7) { start(); if (cz.n > 0) czInfo.layout = czInfo.standard } }
        }
    }
    Component { id: waveform; ControlBar { info: BarInfo { durationSec: 1540; position: 0.0762; timeText: "00:02:10"; volume: 0.371; wave: win.demoWave } } }
    Component { id: timeline; ControlBar { info: BarInfo { durationSec: 1540; position: 135 / 1540; volume: 0.371; syncOn: true
        syncCues: [[300, 311], [325, 356], [377, 459], [495, 578], [613, 648], [764, 785], [887, 1000], [1021, 1094], [1155, 1221], [1249, 1298], [1360, 1409]].map(c => [135 + (c[0] - 873) * 50 / 1238, 135 + (c[1] - 873) * 50 / 1238, ""]) } } }
    readonly property var contextItems: [
        { id: 1, text: "Play", icon: "playback_duo", key: "Space" }, { id: 2, text: "Stop", icon: "stop_duo", key: "S" }, { id: 3, text: "Previous Item", icon: "previous_duo", key: "P" },
        { id: 4, text: "Next Item", icon: "next_duo", key: "N" }, { id: 5, text: "Record", icon: "record_duo", key: "R" }, { sep: true },
        { id: 6, text: "Hide UI", icon: "ui", key: "Ctrl + \\" }, { sep: true }, { id: 7, text: "Playback", icon: "playback_selected_duo", sub: true }, { id: 8, text: "Video", icon: "video_duo", sub: true },
        { id: 9, text: "Audio", icon: "audio_duo", sub: true }, { id: 10, text: "Subtitle", icon: "subtitles_duo", sub: true }, { sep: true },
        { id: 11, text: "More Settings", icon: "settings_duo", sub: true }, { id: 12, text: "Playlist", icon: "playlist_duo", sub: true }, { id: 13, text: "Open Media", icon: "file_duo", sub: true },
        { id: 14, text: "Quit Pylon", icon: "quit_duo", key: "Ctrl + Q" }]
    Component { id: context; Item { PMenu { visible: true; x: 0; y: 0; menuWidth: 292; items: win.contextItems; enter: null; closePolicy: PMenu.NoAutoClose } } }

    // --- menus/dropdown_generic.png ---
    Component {
        id: dropdown
        Item {
            PDropdown { x: 21 * Theme.s; y: 21 * Theme.s; width: 364 * Theme.s; height: 48 * Theme.s; options: [1, 2, 3, 4, 5].map(i => [i, "Dropdown"]); value: 1
                        Component.onCompleted: menu.open() }
        }
    }

    // --- dialogues/open_network_stream.png ---
    component NetworkBody: Item {
        property alias url: urlField.text
        PText { x: 20 * Theme.s; y: Math.round(86.5 * Theme.s - height / 2); text: "Network URL"; font.pixelSize: Theme.fontTitle; color: Theme.title }
        PText { x: 20 * Theme.s; y: Math.round(118 * Theme.s - height / 2); text: "You can enter multiple links to load."; color: Theme.textDim }
        PTextField { id: urlField; x: 20 * Theme.s; y: 150 * Theme.s; width: 1008 * Theme.s; height: 194 * Theme.s; multiline: true; placeholder: "e.g., https://www.example.com/stream.avi" }
        Rectangle { x: 20 * Theme.s; y: 363.5 * Theme.s; width: 1008 * Theme.s; height: Theme.s; color: Theme.separator }
        PText { id: pn; x: 20 * Theme.s; y: Math.round(398.5 * Theme.s - height / 2); text: "Playlist Name"; font.pixelSize: Theme.fontTitle; color: Theme.title }
        PText { x: 127 * Theme.s; anchors.verticalCenter: pn.verticalCenter; text: "(optional)"; font.pixelSize: Theme.fontTitle; color: Theme.textDim }
        PText { x: 20 * Theme.s; y: Math.round(430 * Theme.s - height / 2); text: "The playlist will be saved and displayed with this title."; color: Theme.textDim }
        PTextField { x: 20 * Theme.s; y: 464 * Theme.s; width: 1008 * Theme.s; height: 37 * Theme.s; placeholder: "e.g., Favorite TV Channels" }
    }
    Component {
        id: network
        Item { PDialog { visible: true; x: 0; y: 0; title: "Open Network Stream"; dim: false; enter: null; exit: null; canSave: nb.url !== ""; NetworkBody { id: nb } } }
    }

    // --- tout, états compris ---
    Component {
        id: all
        Item {
            id: g
            property real val: 0.4
            property bool sw: true
            property string seg: "a"
            property string tab: "playback"
            property int dd: 1
            component Cap: PText { color: Theme.textDim; font.pixelSize: Theme.fontSmall }

            Cap { x: 40 * Theme.s; y: 30 * Theme.s; text: "BUTTONS" }
            Row {
                x: 40 * Theme.s; y: 56 * Theme.s; spacing: 16 * Theme.s
                PButton { text: "Cancel" }
                PButton { kind: "save"; text: "Save" }
                PButton { kind: "save"; text: "Save"; enabled: false }
                PButton { kind: "solid"; text: "Next" }
            }
            PButton { x: 40 * Theme.s; y: 104 * Theme.s; width: 448 * Theme.s; height: 38 * Theme.s; kind: "wide"; text: "Advanced Options"; trailingIcon: "chevron_right" }
            Cap { x: 40 * Theme.s; y: 170 * Theme.s; text: "TOGGLE, SEGMENTED, ACCENT" }
            Row { x: 40 * Theme.s; y: 196 * Theme.s; spacing: 16 * Theme.s
                PToggle { checked: g.sw; onToggled: (v) => g.sw = v }
                PToggle { checked: !g.sw; onToggled: (v) => g.sw = !v }
                PInfoTip { text: "Help shown when the pointer is over the icon."; anchors.verticalCenter: parent.verticalCenter }
            }
            PSegmented { x: 40 * Theme.s; y: 244 * Theme.s; value: g.seg; options: [["a", "Dark"], ["b", "Light"], ["c", "System"]]; onPicked: (v) => g.seg = v }
            PSwatches { x: 40 * Theme.s; y: 296 * Theme.s; width: 356 * Theme.s }
            Cap { x: 40 * Theme.s; y: 360 * Theme.s; text: "SLIDER" }
            PSlider { x: 40 * Theme.s; y: 386 * Theme.s; value: g.val; onMoved: (v) => g.val = v }
            PSlider { x: 40 * Theme.s; y: 430 * Theme.s; from: -10; to: 10; origin: 0; value: g.val * 20 - 10; onMoved: (v) => g.val = (v + 10) / 20; labels: ["-10 s", "0 s", "+10 s"] }
            PSlider { x: 40 * Theme.s; y: 500 * Theme.s; ticks: 7; value: g.val; onMoved: (v) => g.val = v; labels: ["0.25", "0.5", "0.75", "1", "1.25", "1.5", "1.75", "2"] }
            Cap { x: 40 * Theme.s; y: 580 * Theme.s; text: "TEXT FIELD" }
            PTextField { x: 40 * Theme.s; y: 606 * Theme.s; text: "1.000 fps" }
            PTextField { x: 196 * Theme.s; y: 606 * Theme.s; text: "#B8B8B8"; swatch: "#B8B8B8" }
            PTextField { x: 352 * Theme.s; y: 606 * Theme.s; placeholder: "Search"; icon: "search"; bordered: false; fill: Theme.field }
            Cap { x: 40 * Theme.s; y: 670 * Theme.s; text: "TABS" }
            PTabs { x: 40 * Theme.s; y: 696 * Theme.s; current: g.tab; onPicked: (id) => g.tab = id
                    tabs: [{ id: "playback", label: "Video", icon: "video", active: "video_duo" }, { id: "audio", label: "Audio", icon: "audio", active: "audio_duo" }, { id: "subs", label: "Subtitles", icon: "subtitles", active: "subtitles_duo" }] }
            Cap { x: 40 * Theme.s; y: 780 * Theme.s; text: "ICONS" }
            Grid { x: 40 * Theme.s; y: 806 * Theme.s; columns: 12; spacing: 14 * Theme.s
                Repeater { model: ["home", "folder", "music", "streaming", "playlist", "recent", "add", "settings", "queue", "search", "pip", "fullscreen",
                                   "home_active", "folder_active", "songs_active", "streaming_active", "playlist_active", "audio_active", "subtitles_active", "settings_active", "favorite_active", "speed_active", "videos_active", "tv_active",
                                   "home_selected", "folder_selected", "songs_selected", "streaming_selected", "tv_selected", "videos_selected", "volume_mute", "volume_low", "volume_medium", "volume_high", "volume_steps", "bookmark"]
                    delegate: SvgIcon { required property string modelData; name: modelData } } }
            Cap { x: 560 * Theme.s; y: 30 * Theme.s; text: "DROPDOWN" }
            PDropdown { x: 560 * Theme.s; y: 56 * Theme.s; height: 48 * Theme.s; options: [1, 2, 3, 4].map(i => [i, "Choice " + i]); value: g.dd; onPicked: (v) => g.dd = v }
            Cap { x: 960 * Theme.s; y: 30 * Theme.s; text: "MENU" }
            PButton { x: 1030 * Theme.s; y: 22 * Theme.s; text: "Open menu"; onClicked: m.open() }
            PMenu { id: m; x: 960 * Theme.s; y: 64 * Theme.s; items: win.mainItems; Component.onCompleted: if (shotPath !== "") open() }
            PMenu { x: 1400 * Theme.s; y: 64 * Theme.s; Component.onCompleted: if (shotPath !== "") open()
                    items: ["Unwatched First", "Watched First", "Newest First", "Oldest First", "Title A-Z"].map((t, i) => ({ id: i, text: t, checked: i === 0 })) }
            Cap { x: 560 * Theme.s; y: 670 * Theme.s; text: "DIALOG" }
            PButton { x: 560 * Theme.s; y: 696 * Theme.s; text: "Open"; onClicked: d.open() }
            PDialog { id: d; title: "Open Network Stream"; canSave: n2.url !== ""; NetworkBody { id: n2 } }
        }
    }
}
