pragma Singleton
import QtQuick

// Couleurs, tailles et textes du design (1920 x 1080). 1 unité = 1 pixel du design, multipliée par `s`.
QtObject {
    id: theme

    // --- échelle ---
    property real autoScale: 1                 // largeur logique de l'écran / 1920, bornée (posée par Main.qml)
    property real userScale: 0                 // choix de l'utilisateur ; 0 = automatique
    readonly property real s: userScale > 0 ? Math.max(0.75, Math.min(1.5, userScale)) : autoScale
    // Écrans pas encore redessinés : leurs cotes viennent d'une capture réduite à 1122 px. À retirer à la fin.
    readonly property real u: s * 1.711

    // --- réglages ---
    property color accent: "#38BDF8"
    property bool light: false                 // seul le lecteur est dessiné en clair ; le reste est dérivé

    readonly property var accents: [
        { name: qsTr("Orange"), value: "#D37918" },
        { name: qsTr("Red"),    value: "#E15032" },
        { name: qsTr("Yellow"), value: "#C49E23" },
        { name: qsTr("Green"),  value: "#19A234" },
        { name: qsTr("Cyan"),   value: "#18AAD3" },
        { name: qsTr("Blue"),   value: "#185DD3" },
        { name: qsTr("Purple"), value: "#8E42FF" },
        { name: qsTr("Pink"),   value: "#F052B3" },
        { name: qsTr("Gray"),   value: "#AFAFAF" },
        { name: qsTr("Sky"),    value: "#38BDF8" }   // couleur de Pylon, en plus des 9 du design
    ]

    // --- accent et dérivés ---
    function shade(c, k) { return Qt.rgba(c.r * k, c.g * k, c.b * k, 1) }
    function mix(a, b, t) { return Qt.rgba(a.r * t + b.r * (1 - t), a.g * t + b.g * (1 - t), a.b * t + b.b * (1 - t), 1) }
    function hex(c) { return c.toString().slice(-6) }
    readonly property color accentDim: light ? mix(accent, track, 0.35) : shade(accent, 0.26)
    readonly property color accentMid: light ? accent : shade(accent, 0.8125)
    readonly property color accentHandle: light ? Qt.lighter(accent, 1.1) : accent   // poignée de la barre de lecture
    readonly property color accentOnDim: light ? Qt.darker(accent, 1.7) : accent     // texte posé sur accentDim
    readonly property color accentText: "#151515"

    // --- surfaces ---
    readonly property color windowBg: light ? "#ababaa" : "#1b1b1b"
    readonly property color stageBg: "#2d2b29"
    readonly property color libBg: light ? "#c1c1c1" : "#0e0e0e"
    readonly property color compactBg: light ? "#c1c1c1" : "#0f0f0f"
    readonly property color sideBg: light ? "#ababaa" : "#191919"
    readonly property color panelBg: light ? "#f2c1c1c1" : "#f20e0e0e"
    readonly property color panelFootBg: light ? "#c1c1c1" : "#0e0e0e"
    readonly property color dialogBg: light ? "#f2c1c1c1" : "#f2181818"
    readonly property color menuBg: light ? "#f2cfcfcf" : "#f2181818"
    readonly property color menuHover: light ? "#bdbdbd" : "#1f1f1f"
    readonly property color navActive: light ? "#a2a2a2" : "#222222"
    readonly property color sheet: light ? "#cacaca" : "#181818"            // colonne de navigation, bouton large
    readonly property color header: light ? "#ababaa" : "#090909"
    readonly property color track: light ? "#dedede" : "#090909"
    readonly property color field: light ? "#d4d4d4" : "#151515"
    readonly property color control: light ? "#b8b8b8" : "#191919"
    readonly property color controlHover: light ? "#adadad" : "#222222"
    readonly property color fieldBorder: light ? "#adadad" : "#191919"
    readonly property color knobOff: light ? "#7d7d7d" : "#404040"
    readonly property color sliderOff: light ? "#c4c4c4" : "#232323"         // curseur d'un effet éteint
    readonly property color sliderOffKnob: light ? "#8a8a8a" : "#707070"
    readonly property color sheetRule: light ? "#a8a8a8" : "#1e1e1e"
    readonly property color panelRule: light ? "#727271" : "#181818"         // trait sous l'en-tête du panneau de gauche
    readonly property color folderTile: light ? "#d0d0d0" : "#1e1e1e"
    readonly property color coverBg: "#303d34"                              // pochette de remplacement
    readonly property color coverNote: "#1ed760"
    readonly property color playingVeil: Qt.alpha(mix(accent, windowBg, 0.07), 0.75)   // vignette du fichier en cours
    // mode musique : barres un peu transparentes, la pochette floutée passe dessous
    readonly property color musicBar: light ? "#f2ababaa" : "#f2181818"
    readonly property color musicBarLine: light ? "#a2a2a1" : "#222222"
    readonly property color musicTop: light ? "#ababaa" : "#1b1b1b"
    readonly property color musicTopEnd: light ? "#ababaa" : "#1e1e1e"
    readonly property color trackTitle: "#969696"                           // posé sur une image toujours sombre
    readonly property color separator: light ? "#a8a8a8" : "#1f1f1f"
    readonly property color dialogRule: light ? "#a8a8a8" : "#1d1d1d"
    readonly property color dropEdge: light ? "#8f8f8f" : "#2d2d2d"         // pointillés autour de la zone où déposer des fichiers
    readonly property color linkDash: light ? "#9a9a9a" : "#232323"         // pointillés entre une vidéo et ses sous-titres
    readonly property color addBg: light ? "#c4c4c4" : "#161616"
    readonly property color barDivider: light ? "#a2a2a1" : "#303030"
    readonly property color osdBg: Qt.rgba(0, 0, 0, 0.72)                    // indication posée sur l'image : la même en clair et en sombre
    readonly property color osdText: "#ffffff"
    readonly property color osdTrack: "#33ffffff"
    readonly property color osdOver: "#e8a13a"                               // volume au-dessus de 100 %
    readonly property color focusRing: light ? Qt.darker(accent, 1.5) : accent                     // élément visé au clavier
    readonly property color dash: light ? "#6f6f6f" : "#6b6b6b"             // cadres du mode personnalisation
    readonly property color cue: light ? "#33000000" : "#24ffffff"          // réplique sur la frise des sous-titres
    readonly property color keyEdge: light ? "#8f8f8f" : "#373737"          // touches dessinées du premier lancement
    readonly property color keySide: light ? "#9a9a9a" : "#212121"
    readonly property color sampleLight: "#afafaf"                          // vignettes « Light » et « Dark »
    readonly property color sampleDark: "#222222"
    readonly property color saveOff: light ? "#bfbbb6" : "#1f1e1d"
    readonly property color tick: light ? "#a9a49e" : "#221e19"
    readonly property color swatchEdge: "#ffffff"
    readonly property color dim: "#73000000"                                // fenêtre assombrie sous un dialogue
    readonly property color shadow: "#73000000"
    readonly property color shadowSoft: "#40000000"                         // autour du mini-lecteur

    // --- textes et icônes ---
    readonly property color title: light ? "#1f1f1f" : "#c6c6c6"            // titres de section
    readonly property color textActive: light ? "#111111" : "#eaeaea"
    readonly property color heading: light ? "#1f1f1f" : "#969696"          // titres des panneaux, pistes
    readonly property color text: light ? "#2e2e2e" : "#8f8f8f"
    readonly property color textDim: "#6b6b6b"
    readonly property color fileNew: light ? "#8f8f8f" : "#969696"         // panneau de gauche : fichier pas encore vu
    readonly property color crumbNow: "#8f8f8f"        // lieu affiché, au bout du fil d'Ariane
    readonly property color crumbMark: "#404040"
    readonly property color textFaint: light ? "#7d7d7d" : "#404040"        // texte d'exemple, icône info
    readonly property color textOff: light ? "#8f8a84" : "#52504d"
    readonly property color ico: light ? "#2e2e2e" : "#8f8f8f"
    readonly property color icoOff: light ? "#8f8f8f" : "#363636"          // flèche sans suite
    readonly property color icoHover: light ? "#000000" : "#d0d0d0"

    // --- volume : ne suit pas l'accent ---
    readonly property var volumeStops: [[0, "#95D318"], [0.58, "#B2A918"], [0.79, "#D37918"], [1, "#FF3737"]]
    readonly property color volumeTrack: light ? "#888888" : "#090909"

    // --- tailles (unités du design) ---
    readonly property real fontSmall: 12 * s
    readonly property real fontBase: 14 * s
    readonly property string monoFamily: "Consolas"                          // touches : la police du design n'est pas fournie
    readonly property real fontMono: 15.3 * s
    readonly property real fontTitle: 16 * s
    readonly property real fontSection: 20 * s
    readonly property real fontTrack: 24 * s
    readonly property real fontHero: 32 * s
    readonly property real radius: 6 * s
    readonly property real radiusInner: 4 * s
    readonly property real radiusPanel: 10 * s
    readonly property real radiusCover: 20 * s
    readonly property real border: 2 * s
    readonly property real iconSize: 24 * s

    // --- anciens noms, pour les écrans pas encore redessinés ---
    readonly property color ground: "#272523"
    readonly property color borderTop: light ? "#a2a2a1" : "#1d1d1c"
    readonly property color borderBottom: light ? "#a2a2a1" : "#1e1e1e"
    readonly property color divider: light ? "#727271" : "#2e2e2e"
    readonly property color popupBg: light ? "#cfcfcf" : "#181818"
    readonly property color popupBorder: light ? "#9a9a9a" : "#222222"
    readonly property color popupHover: light ? "#bdbdbd" : "#222222"
    readonly property color libText: text
    readonly property color libBright: light ? "#000000" : "#d8d8d8"
    readonly property color tileBg: light ? "#d0d0d0" : "#1e1e1e"
    readonly property color musicBg: "#34423a"
    readonly property color musicFg: "#1ed760"
    readonly property color watermark: "#3a3836"
    readonly property color trackFill: accentDim
    readonly property color volumeFrom: light ? "#b2d046" : "#79a613"
    readonly property color volumeTo: "#a06c13"
}
