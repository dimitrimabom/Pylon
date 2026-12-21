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

    readonly property color windowBg: "#1b1b1b"
    readonly property color stageBg: "#2d2b29"
    readonly property color ground: "#272523"
    readonly property color borderTop: "#1d1d1c"
    readonly property color borderBottom: "#1e1e1e"
    readonly property color track: "#090909"
    readonly property color text: "#999999"
    readonly property color ico: "#8c8c8c"
    readonly property color icoHover: "#d0d0d0"
    readonly property color divider: "#2e2e2e"
    readonly property color watermark: "#3a3836"
    readonly property color accentText: "#1b1b1b"   // icône posée sur la pastille d'accent

    // partie jouée de la barre de progression : 22 % de l'accent sur le fond de la piste
    readonly property color trackFill: Qt.rgba(accent.r * 0.22 + 0.0353 * 0.78,
                                               accent.g * 0.22 + 0.0353 * 0.78,
                                               accent.b * 0.22 + 0.0353 * 0.78, 1)

    // dégradé du volume (mesuré sur le début, fin estimée)
    readonly property color volumeFrom: "#79a613"
    readonly property color volumeTo: "#a06c13"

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
