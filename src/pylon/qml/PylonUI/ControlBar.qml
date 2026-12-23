import QtQuick

// Barre de contrôle : une ou deux rangées de 54.
Item {
    id: root
    property BarInfo info: BarInfo {}
    property var editor: null
    property bool lined: false                // trait au-dessus des rangées
    readonly property alias row: lower
    readonly property alias upperRow: upper
    signal customize

    readonly property real unit: width / Theme.s
    readonly property bool compact: unit < 800 && !info.editing             // petite fenêtre (picture in picture) : lecture et barre seulement
    readonly property bool double: info.editing || (!compact && info.shown.upper.length > 0)
    // la rangée qui porte la barre de lecture : position de celle-ci, pour la vignette de survol
    readonly property real seekTop: double && upper.slotOf("seek") ? 0 : lower.y

    // musique : ni sous-titres ni réglages de lecture, et les sauts de 15 s autour du bouton lecture
    function forMusic(items) {
        var l = items.filter(i => i !== "subs" && i !== "settings"), p = l.indexOf("play")
        if (p >= 0 && unit >= 900 && info.layout.lower.concat(info.layout.upper, info.layout.top).indexOf("forward15") < 0 && info.layout.lower.indexOf("backward15") < 0) l.splice(p, 1, "backward15", "play", "forward15")
        return l
    }
    function fit(items) { return info.music && !info.editing ? forMusic(items) : items }

    implicitHeight: (double ? 108 : 54) * Theme.s
    Rectangle { anchors.fill: parent; color: root.info.music ? Theme.musicBar : Theme.windowBg }
    Rectangle { visible: root.info.music || root.lined; width: parent.width; height: Theme.s; color: Theme.musicBarLine }
    Rectangle { visible: root.double && root.lined; y: 54 * Theme.s; width: parent.width; height: Theme.s; color: Theme.musicBarLine }
    MouseArea {                               // un clic à côté d'un bouton ne met pas la vidéo en pause
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (m) => { if (m.button === Qt.RightButton && !root.info.editing && !root.compact) root.customize() }
    }
    BarRow {
        id: upper
        visible: root.double
        name: "upper"; info: root.info; editor: root.editor; editing: root.info.editing
        width: parent.width; height: 54 * Theme.s
        items: root.double ? root.fit(root.info.shown.upper) : []
    }
    BarRow {
        id: lower
        y: root.double ? 54 * Theme.s : 0
        name: "lower"; info: root.info; editor: root.editor; editing: root.info.editing
        width: parent.width; height: 54 * Theme.s
        brief: root.compact
        items: root.compact ? ["prev", "play", "next", "seek", "pip"] : root.fit(root.info.shown.lower)
    }
}
