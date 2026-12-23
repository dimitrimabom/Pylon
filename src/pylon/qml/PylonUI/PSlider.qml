import QtQuick

// Curseur des panneaux : piste de 16, poignée 8 x 24. Double-clic = valeur par défaut.
Item {
    id: root
    property real from: 0
    property real to: 1
    property real value: 0
    property real defaultValue: from
    property real origin: from             // le remplissage part d'ici (0 pour un décalage −10 / +10)
    property real stepSize: 0
    property int ticks: 0                  // nombre d'intervalles ; 0 = pas de graduation
    property bool gray: false              // curseur d'un effet éteint
    property color tickOn: Theme.mix(Theme.accent, Theme.accentDim, 0.13)
    property var labels: []                // textes répartis sous la piste
    property bool underKnob: false         // textes centrés sous les places de la poignée, et non sous les graduations
    property real labelInset: ticks > 0 ? 2 : 0
    property real labelY: ticks > 0 ? 34 : 30
    signal moved(real value)
    property string naming: ""
    property string help: ""
    readonly property real minimumValue: from
    readonly property real maximumValue: to

    implicitWidth: 360 * Theme.s
    implicitHeight: (labels.length ? 49 : 24) * Theme.s
    readonly property real handleW: 8 * Theme.s
    readonly property real travel: width - 2 * Theme.border - handleW
    // Place de la poignée, relevée sur les images du design. Sans graduation : elle parcourt la piste d'un bord à l'autre.
    // Avec : elle est centrée sur la graduation, sans sortir de la piste. Avec graduations et textes (vitesse) :
    // retrait = largeur de la poignée x f². `emitAt` est la fonction inverse.
    readonly property real span: width - 2 * Theme.border
    function place(v) { var f = Math.max(0, Math.min(1, (v - from) / (to - from)));
                        if (ticks === 0) return Theme.border + f * travel
                        if (labels.length === 0) return Theme.border + Math.max(0, Math.min(travel, f * span - handleW / 2))
                        return Theme.border + f * span - handleW * f * f }
    function emitAt(px) {
        var x = Math.max(0, Math.min(travel, px - Theme.border - handleW / 2))
        if (ticks === 0) set(from + x / travel * (to - from))
        else if (labels.length === 0) set(px <= Theme.border + handleW / 2 ? from : px >= width - Theme.border - handleW / 2 ? to : from + (px - Theme.border) / span * (to - from))
        else set(from + (span - Math.sqrt(span * span - 4 * handleW * x)) / (2 * handleW) * (to - from))
    }
    function set(v) {
        if (stepSize > 0) v = from + Math.round((v - from) / stepSize) * stepSize
        moved(Math.max(from, Math.min(to, Number(v.toFixed(6)))))
    }
    readonly property real keyStep: stepSize > 0 ? stepSize : (to - from) / 100
    activeFocusOnTab: true
    property bool byMouse: false           // à la souris, les flèches continuent de piloter la vidéo
    onActiveFocusChanged: if (!activeFocus) byMouse = false
    Keys.onShortcutOverride: (e) => e.accepted = !byMouse && (e.key === Qt.Key_Left || e.key === Qt.Key_Right)
    Keys.onLeftPressed: set(value - keyStep)
    Keys.onRightPressed: set(value + keyStep)
    Accessible.role: Accessible.Slider
    Accessible.name: naming
    Accessible.description: help
    Accessible.focusable: true
    Accessible.onIncreaseAction: set(value + keyStep)
    Accessible.onDecreaseAction: set(value - keyStep)

    Rectangle {
        id: bar
        y: 4 * Theme.s
        width: parent.width; height: 16 * Theme.s
        radius: 5 * Theme.s
        color: Theme.track
        Rectangle {
            readonly property real a: root.origin === root.from ? Theme.border : root.place(root.origin) + (root.value < root.origin ? root.handleW : 0)
            readonly property real b: handle.x + root.handleW / 2
            x: Math.min(a, b); width: Math.abs(b - a)
            y: Theme.border; height: parent.height - 2 * Theme.border
            radius: 3 * Theme.s
            color: root.gray ? Theme.sliderOff : Theme.accentDim
        }
        Repeater {
            model: Math.max(0, root.ticks - 1)
            delegate: Rectangle {
                required property int index
                readonly property real v: root.from + (index + 1) * (root.to - root.from) / root.ticks
                x: Theme.border + (index + 1) * (bar.width - 2 * Theme.border) / root.ticks - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 2 * Theme.s; height: 8 * Theme.s
                color: v < root.value ? root.tickOn : Theme.tick
            }
        }
    }
    Rectangle {
        id: handle
        x: root.place(root.value)
        width: root.handleW; height: 24 * Theme.s
        radius: 3 * Theme.s
        color: root.gray ? Theme.sliderOffKnob : Theme.accentMid
    }
    Repeater {
        model: root.labels
        delegate: PText {
            required property int index
            required property var modelData
            readonly property real c: root.underKnob ? Theme.border + root.handleW / 2 + index * root.travel / Math.max(1, root.labels.length - 1) : Theme.border + index * (root.width - 2 * Theme.border) / Math.max(1, root.labels.length - 1)
            x: Math.max(0, Math.min(root.width - width, c - width / 2)) + (index === 0 ? root.labelInset * Theme.s : 0)
            y: root.labelY * Theme.s
            text: modelData
            font.pixelSize: Theme.fontSmall
            color: Theme.textDim
        }
    }
    MouseArea {
        width: parent.width; height: 24 * Theme.s
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: (m) => { root.byMouse = true; root.forceActiveFocus(); root.emitAt(m.x) }
        onPositionChanged: (m) => root.emitAt(m.x)
        onDoubleClicked: root.moved(root.defaultValue)
    }
}
