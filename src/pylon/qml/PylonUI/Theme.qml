pragma Singleton
import QtQuick

// Toutes les couleurs et cotes viennent de la capture du design (mesurées au pixel).
// Les tailles du design sont en "unités design" ; on les multiplie par `s`.
QtObject {
    property color accent: "#38BDF8"

    // échelle : 1 unité design = s pixels écran. La fenêtre du design fait 1122 x 634 unités.
    readonly property real s: 1.15
    // les textes du design sont très petits (7,6 u) : on les agrandit un peu pour rester lisibles
    readonly property real textBoost: 1.3

    // thème clair : seules les barres changent, la zone vidéo reste sombre (comme le design)
    property bool light: false

    readonly property color windowBg: light ? "#ababaa" : "#1b1b1b"
    readonly property color stageBg: "#2d2b29"
    readonly property color ground: "#272523"
    readonly property color borderTop: light ? "#a2a2a1" : "#1d1d1c"
    readonly property color borderBottom: light ? "#a2a2a1" : "#1e1e1e"
    readonly property color track: light ? "#dedede" : "#090909"
    readonly property color text: light ? "#2b2b2b" : "#999999"
    readonly property color ico: light ? "#3a3a3a" : "#8c8c8c"
    readonly property color icoHover: light ? "#000000" : "#d0d0d0"
    readonly property color divider: light ? "#727271" : "#2e2e2e"
    readonly property color textDim: light ? "#555555" : "#6c6c6c"
    readonly property color popupBg: light ? "#cfcfcf" : "#232323"
    readonly property color popupBorder: light ? "#9a9a9a" : "#343434"
    readonly property color popupHover: light ? "#bdbdbd" : "#2e2e2e"
    // bibliothèque (mesuré sur Player-3 : fond #0e0e0e, panneau latéral #191919, champ #151515)
    readonly property color libBg: light ? "#c1c1c1" : "#0e0e0e"
    readonly property color sideBg: light ? "#b4b4b4" : "#191919"
    readonly property color field: light ? "#d4d4d4" : "#151515"
    readonly property color libText: light ? "#2b2b2b" : "#8f8f8f"
    readonly property color libBright: light ? "#000000" : "#d8d8d8"
    readonly property color tileBg: light ? "#d0d0d0" : "#1e1e1e"
    readonly property color musicBg: "#34423a"
    readonly property color musicFg: "#1ed760"
    readonly property color watermark: "#3a3836"
    readonly property color accentText: "#1b1b1b"   // icône posée sur la pastille d'accent

    // partie jouée de la barre de progression : mélange accent / fond de la piste
    readonly property real mixT: light ? 0.38 : 0.22
    readonly property color trackBase: light ? "#dedede" : "#090909"
    readonly property color trackFill: Qt.rgba(accent.r * mixT + trackBase.r * (1 - mixT),
                                               accent.g * mixT + trackBase.g * (1 - mixT),
                                               accent.b * mixT + trackBase.b * (1 - mixT), 1)

    // dégradé du volume (mesuré sur le début, fin estimée)
    readonly property color volumeFrom: light ? "#b2d046" : "#79a613"
    readonly property color volumeTo: "#a06c13"
    readonly property color volumeTrack: light ? "#888888" : "#090909"

    readonly property var accents: [
        { name: "Ciel",   value: "#38BDF8" },
        { name: "Orange", value: "#E07F1C" },
        { name: "Jaune",  value: "#E3C12B" },
        { name: "Vert",   value: "#34B05A" },
        { name: "Violet", value: "#8B5CF6" },
        { name: "Rose",   value: "#EC4899" },
        { name: "Gris",   value: "#9CA3AF" }
    ]

    function px(design) { return design * s }
    function textPx(design) { return design * s * textBoost }
}
