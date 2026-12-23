import QtQuick
import QtQuick.Window

// Barre du haut (41 de haut) : logo, puis les éléments choisis. Elle sert aussi à déplacer la fenêtre.
Item {
    id: root
    property var win: null
    property BarInfo info: BarInfo {}
    property var editor: null
    property bool library: false          // bibliothèque : barre fixe, sans panneau ni dossier
    property bool bare: false             // aperçu du premier lancement : logo et boutons de fenêtre seulement
    readonly property alias row: line
    signal customize
    implicitHeight: (bare ? 40 : 41) * Theme.s

    Rectangle { visible: !root.info.music || root.library; anchors.fill: parent; color: Theme.windowBg }
    Rectangle {
        visible: root.info.music && !root.library; width: parent.width; height: 40 * Theme.s
        gradient: Gradient { GradientStop { position: 0; color: Theme.musicTop } GradientStop { position: 1; color: Theme.musicTopEnd } }
    }

    // glisser la fenêtre par la barre ; double-clic = agrandir ; clic droit = personnaliser
    DragHandler {
        target: null
        enabled: !root.info.editing
        onActiveChanged: if (active && root.win) root.win.startSystemMove()
    }
    TapHandler { enabled: !root.info.editing; onDoubleTapped: root.info.acted("maximize") }
    TapHandler { enabled: !root.info.editing && !root.library; acceptedButtons: Qt.RightButton; onTapped: root.customize() }

    // logo Pylon : 22 de haut, à la place du cône
    Item {
        x: 25 * Theme.s; y: 20 * Theme.s
        Icon {
            x: -60 * Theme.u * scale; y: -59 * Theme.u * scale
            vw: 120; vh: 120
            scale: 20.3 / 1.711 / 108
            transformOrigin: Item.TopLeft
            strokePath: Glyphs.pylon
            strokeWidth: 11
            color: Theme.accent
        }
    }
    BarRow {
        id: line
        name: "top"
        info: root.info; editor: root.editor; editing: root.info.editing
        width: parent.width; height: 40 * Theme.s
        cy: 20; lead: 50; tail: 6
        readonly property var keys: ["minimize", "maximize", "fullscreen", "close"]
        items: root.bare ? ["spacer"].concat(keys) : root.library ? ["menu", "spacer", "title", "spacer"].concat(keys) : root.info.shown.top
    }
}
