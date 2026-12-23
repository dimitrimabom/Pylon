import QtQuick
import QtQuick.Shapes

// Barre de lecture (28 de haut), trois dessins : normale, forme d'onde (`wave`), frise des sous-titres (`syncMode`).
// La frise montre `span` secondes autour de la lecture : la poignée reste au milieu et les répliques défilent.
Item {
    id: root
    property real value: 0          // 0 à 1
    property real duration: 0       // secondes
    property var marks: []          // signets : [id, secondes]
    property var wave: []           // hauteurs de 0 à 1 ; vide = barre normale
    property bool syncMode: false
    property var cues: []           // [début s, fin s, texte]
    property real delaySec: 0
    readonly property bool waveMode: !syncMode && wave.length > 0
    signal moved(real v)
    signal delayStep(int ms)
    signal cueJump(int dir)
    signal hovered(real sec, real x)    // seconde sous la souris ; sec < 0 = sortie

    readonly property real unit: width / Theme.s                 // largeur en unités du design
    readonly property real knob: waveMode ? 4 : 8
    readonly property real usable: Math.max(1, unit - 4 - knob)
    readonly property real span: unit / (1238 / 50)              // 50 s sur la largeur du design
    readonly property real now: value * duration
    readonly property real handleX: syncMode ? unit / 2 - 4 : 2 + value * usable

    implicitHeight: 28 * Theme.s
    // les flèches gauche et droite avancent et reculent déjà partout dans le lecteur
    readonly property real minimumValue: 0
    readonly property real maximumValue: 1
    readonly property real stepSize: duration > 0 ? 5 / duration : 0.05
    function nudge(d) { if (duration > 0) moved(Math.max(0, Math.min(1, value + d * stepSize))) }
    activeFocusOnTab: duration > 0
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Seek")
    Accessible.focusable: true
    Accessible.onIncreaseAction: nudge(1)
    Accessible.onDecreaseAction: nudge(-1)

    // seconde -> position (unités), et l'inverse
    function xOf(t) { return syncMode ? unit / 2 + (t - now) * unit / span : 2 + knob / 2 + (duration > 0 ? t / duration : 0) * usable }
    function at(x) {
        var t = syncMode ? now + (x - unit / 2) * span / unit : (x - 2 - knob / 2) / usable * duration
        return Math.max(0, Math.min(duration, t))
    }
    function seekPx(px) {
        if (syncMode) { if (duration > 0) moved(at(px / Theme.s) / duration) }
        else moved(Math.max(0, Math.min(1, (px / Theme.s - 2 - knob / 2) / usable)))
    }

    Rectangle { anchors.fill: parent; radius: 5 * Theme.s; color: Theme.track }

    // --- normale ---
    Rectangle {
        visible: !root.waveMode && !root.syncMode
        x: 2 * Theme.s; y: 2 * Theme.s
        width: (root.handleX + 4 - 2) * Theme.s; height: 24 * Theme.s
        radius: 3 * Theme.s
        color: Theme.accentDim
    }

    // --- forme d'onde : traits de 2 tous les 5, de 2 à 14 de haut ---
    Repeater {
        model: root.waveMode ? Math.max(0, Math.floor((root.unit - 14) / 5) + 1) : 0
        Rectangle {
            required property int index
            readonly property int count: Math.max(1, Math.floor((root.unit - 14) / 5) + 1)
            readonly property real px: 6 + 5 * index
            visible: px + 3 <= root.handleX || px >= root.handleX + root.knob + 1
            x: px * Theme.s
            width: 2 * Theme.s
            height: Math.max(1, Math.round(7 * root.wave[Math.min(root.wave.length - 1, Math.floor(index / count * root.wave.length))])) * 2 * Theme.s
            y: 14 * Theme.s - height / 2
            radius: 0.5 * Theme.s
            color: px < root.handleX ? Theme.accentMid : Theme.knobOff
        }
    }

    // --- frise des sous-titres ---
    component Cues: Item {
        id: strip
        property real from: 0
        property real to: 0
        x: from * Theme.s; width: Math.max(0, to - from) * Theme.s; height: root.height
        clip: true
        Repeater {
            model: root.syncMode ? root.cues : []
            Rectangle {
                required property var modelData
                readonly property real a: root.xOf(modelData[0] + root.delaySec)
                readonly property real b: root.xOf(modelData[1] + root.delaySec)
                visible: b > strip.from && a < strip.to
                x: (a - strip.from) * Theme.s; y: 2 * Theme.s
                width: Math.max(1, b - a) * Theme.s; height: 24 * Theme.s
                color: Theme.cue
            }
        }
    }
    Rectangle {
        visible: root.syncMode && width > 0
        readonly property real start: Math.max(46, root.xOf(0))
        x: start * Theme.s; y: 2 * Theme.s
        width: Math.max(0, root.handleX - 17 - start) * Theme.s; height: 24 * Theme.s
        topRightRadius: 4 * Theme.s; bottomRightRadius: 4 * Theme.s
        color: Theme.accentDim
    }
    Cues { from: 46; to: root.handleX - 17 }
    Cues { from: root.handleX + 18; to: root.unit - 46 }

    // signets
    Repeater {
        model: root.duration > 0 ? root.marks : []
        Rectangle {
            required property var modelData
            readonly property real px: root.xOf(modelData[1])
            visible: !root.syncMode || (px > 46 && px < root.unit - 46)
            x: (px - 1) * Theme.s; y: 2 * Theme.s
            width: 2 * Theme.s; height: 24 * Theme.s
            color: Theme.ico
        }
    }

    // poignée
    Rectangle {
        x: root.handleX * Theme.s; y: 2 * Theme.s
        width: root.knob * Theme.s; height: 24 * Theme.s
        radius: (root.waveMode ? 1 : 3) * Theme.s
        color: Theme.accentHandle
    }

    MouseArea {
        anchors.fill: parent
        readonly property real over: 6 * Theme.s
        anchors.topMargin: -over; anchors.bottomMargin: -over
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: (m) => { if (!root.syncMode) root.seekPx(m.x) }
        onClicked: (m) => { if (root.syncMode) root.seekPx(m.x) }
        onPositionChanged: (m) => {
            if (pressed && !root.syncMode) root.seekPx(m.x)
            tell()
        }
        function tell() { root.hovered(containsMouse && root.duration > 0 ? root.at(mouseX / Theme.s) : -1, mouseX) }
        onEntered: tell()
        onExited: { root.hovered(-1, 0) }
    }

    // avancer ou retarder les sous-titres ; aller à la réplique d'avant ou d'après
    component SyncButton: Rectangle {
        id: sbtn
        property string icon
        property string label
        signal clicked
        y: 2 * Theme.s; width: 22 * Theme.s; height: 24 * Theme.s
        radius: 4 * Theme.s
        color: sa.containsMouse ? Theme.accent : Theme.accentMid
        opacity: sa.pressed ? 0.8 : 1
        Rectangle { visible: parent.icon === "-" || parent.icon === "+"; anchors.centerIn: parent; width: 12 * Theme.s; height: 2 * Theme.s; color: Theme.accentText }
        Rectangle { visible: parent.icon === "+"; anchors.centerIn: parent; width: 2 * Theme.s; height: 12 * Theme.s; color: Theme.accentText }
        Shape {
            visible: parent.icon === "<" || parent.icon === ">"
            x: parent.width / 2 - 2.5 * Theme.s; y: 6 * Theme.s
            width: 5; height: 12
            scale: Theme.s; transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer
            ShapePath { strokeColor: Theme.accentText; strokeWidth: 1.8; fillColor: "transparent"; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        PathSvg { path: sbtn.icon === "<" ? "M5 0L0.5 6L5 12" : "M0 0L4.5 6L0 12" } }
        }
        Tap { id: sa; anchors.fill: parent; label: sbtn.label; onTapped: sbtn.clicked() }
    }
    SyncButton { visible: root.syncMode; x: 2 * Theme.s; width: 18 * Theme.s; icon: "<"; label: qsTr("Previous subtitle"); onClicked: root.cueJump(-1) }
    SyncButton { visible: root.syncMode; x: 22 * Theme.s; icon: "-"; label: qsTr("Subtitles earlier"); onClicked: root.delayStep(-100) }
    SyncButton { visible: root.syncMode; x: (root.unit - 42) * Theme.s; icon: "+"; label: qsTr("Subtitles later"); onClicked: root.delayStep(100) }
    SyncButton { visible: root.syncMode; x: (root.unit - 18) * Theme.s; width: 18 * Theme.s; icon: ">"; label: qsTr("Next subtitle"); onClicked: root.cueJump(1) }
}
