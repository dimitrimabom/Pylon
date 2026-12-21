import QtQuick
import QtQuick.Window

// Barre de titre de 24 unités : logo, menu, panneau, fil d'Ariane, titre centré, boutons de fenêtre.
// Positions relevées sur la capture du design.
Item {
    id: root
    property var win: null
    property string title: "Pylon"
    property string folderName: "Videos"
    property bool menuOpen: false
    property bool libraryMode: false      // bibliothèque : on masque panneau, dossier et fil d'Ariane
    signal menuClicked
    signal sidebarClicked
    signal pipClicked

    implicitHeight: 24 * Theme.s

    function toggleMaximize() {
        if (!win) return
        win.visibility === Window.Maximized ? win.showNormal() : win.showMaximized()
    }
    function toggleFullscreen() {
        if (!win) return
        win.visibility === Window.FullScreen ? win.showNormal() : win.showFullScreen()
    }

    Rectangle { anchors.fill: parent; color: Theme.windowBg }

    // glisser la fenêtre par la barre ; double-clic = agrandir
    DragHandler {
        target: null
        onActiveChanged: if (active && root.win) root.win.startSystemMove()
    }
    TapHandler { onDoubleTapped: root.toggleMaximize() }

    // logo (boîte 12 x 12)
    Item {
        x: 8 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        width: 12 * Theme.s; height: 12 * Theme.s
        Icon {
            vw: 120; vh: 120
            scale: 0.1
            transformOrigin: Item.TopLeft
            strokePath: Glyphs.pylon
            strokeWidth: 11
            color: Theme.accent
        }
    }

    IconButton {
        x: 33 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        vw: 9; vh: 3
        fillPath: Glyphs.dots
        active: root.menuOpen
        onClicked: root.menuClicked()
    }
    IconButton {
        visible: !root.libraryMode
        x: 54 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        vw: 10; vh: 9
        strokePath: Glyphs.sidebar
        onClicked: root.sidebarClicked()
    }
    Rectangle {
        visible: !root.libraryMode
        x: 74 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(1, Theme.s); height: 11 * Theme.s
        color: Theme.divider
    }
    Icon {
        visible: !root.libraryMode
        x: 84 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        vw: 11; vh: 9
        strokePath: Glyphs.folder
    }
    Text {
        visible: !root.libraryMode
        x: 102 * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        text: root.folderName
        color: Theme.text
        font.pixelSize: Theme.textPx(7.6)
    }

    Text {
        anchors.centerIn: parent
        text: root.title
        color: Theme.text
        font.pixelSize: Theme.textPx(7.6)
    }

    // boutons de fenêtre (centres à 73, 51,5, 30 et 9 unités du bord droit)
    IconButton {
        visible: !root.libraryMode
        anchors.right: parent.right
        anchors.rightMargin: (95 - 5) * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        vw: 10; vh: 8
        strokePath: Glyphs.pip
        onClicked: root.pipClicked()
    }
    IconButton {
        anchors.right: parent.right
        anchors.rightMargin: (73 - 3.5) * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        vw: 7; vh: 2
        strokePath: Glyphs.minimize
        onClicked: if (root.win) root.win.showMinimized()
    }
    IconButton {
        anchors.right: parent.right
        anchors.rightMargin: (51.5 - 4) * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        vw: 8; vh: 8
        strokePath: Glyphs.maximize
        onClicked: root.toggleMaximize()
    }
    IconButton {
        anchors.right: parent.right
        anchors.rightMargin: (30 - 4.5) * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        vw: 9; vh: 9
        strokePath: Glyphs.fullscreen
        onClicked: root.toggleFullscreen()
    }
    IconButton {
        anchors.right: parent.right
        anchors.rightMargin: (9 - 4) * Theme.s
        anchors.verticalCenter: parent.verticalCenter
        vw: 8; vh: 8
        strokePath: Glyphs.close
        onClicked: if (root.win) root.win.close()
    }
}
