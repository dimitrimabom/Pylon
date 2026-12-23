import QtQuick

// Mini-lecteur de la bibliothèque (391 × 339) : clic = retour au lecteur, glisser = coin de gauche ou de droite.
// L'image est dessinée par Main.qml dans la zone previewX/Y/W/H.
Item {
    id: root
    property string title: ""
    property string folderName: ""
    property string artist: ""
    property string cover: ""             // pochette, pour la musique
    property bool music: false
    property real position: 0
    signal opened
    signal queueClicked
    signal dropped                        // lâché après un déplacement : Main le range à gauche ou à droite

    readonly property real previewX: 10 * Theme.s
    readonly property real previewY: 10 * Theme.s
    readonly property real previewW: 371 * Theme.s
    readonly property real previewH: 207 * Theme.s

    width: 391 * Theme.s
    height: 339 * Theme.s
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Back to the player")
    Accessible.focusable: true
    Accessible.onPressAction: opened()
    activeFocusOnTab: true
    Keys.onShortcutOverride: (e) => e.accepted = Focus.on && Focus.isPress(e.key)
    Keys.onPressed: (e) => { if (Focus.isPress(e.key)) { opened(); e.accepted = true } }

    Rectangle {
        anchors.fill: parent
        radius: 14 * Theme.s; color: Theme.windowBg
        Shadow { radius: parent.radius; offset.y: 0; blur: 20 * Theme.s; color: Theme.shadowSoft }
    }
    MouseArea {
        property bool moved: false
        anchors.fill: parent
        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        drag.target: root; drag.axis: Drag.XAxis
        drag.minimumX: 0; drag.maximumX: root.parent ? root.parent.width - root.width * root.scale : 0
        onPressed: moved = false
        onPositionChanged: if (drag.active) moved = true
        onReleased: if (moved) root.dropped()
        onCanceled: if (moved) root.dropped()
        onClicked: if (!moved) root.opened()
    }
    Rectangle {
        x: 8 * Theme.s; y: 8 * Theme.s; width: 375 * Theme.s; height: 211 * Theme.s
        radius: Theme.radius; color: Theme.track
        Rectangle { anchors.fill: parent; anchors.margins: Theme.border; radius: Theme.radiusInner; color: Theme.stageBg }
        Image { visible: root.music; anchors.centerIn: parent; width: root.previewH; height: width; source: root.cover; fillMode: Image.PreserveAspectFit; asynchronous: true }
        SvgIcon { visible: root.music && root.cover === ""; anchors.centerIn: parent; name: "music"; size: 48 * Theme.s }
    }
    Rectangle {
        x: 8 * Theme.s; y: 223 * Theme.s; width: 375 * Theme.s; height: 16 * Theme.s
        radius: Theme.radius; color: Theme.track
        Rectangle { x: Theme.border; y: Theme.border; width: Math.max(0, Math.min(1, root.position)) * (parent.width - 2 * x); height: parent.height - 2 * y; radius: Theme.radiusInner; color: Theme.accentDim }
    }
    PText {
        x: 16 * Theme.s; y: Math.round(271 * Theme.s - height / 2); width: 358 * Theme.s
        elide: Text.ElideRight; font.pixelSize: Theme.fontTitle; color: Theme.heading
        text: root.title
    }
    Row {
        x: 16 * Theme.s; y: 299 * Theme.s
        component Tag: Row {
            property string icon: ""
            property string text: ""
            property real most: 270
            visible: text !== ""
            spacing: 8 * Theme.s
            rightPadding: 21 * Theme.s
            SvgIcon { name: parent.icon }
            PText { y: Math.round(11 * Theme.s - height / 2); width: Math.min(implicitWidth, parent.most * Theme.s); elide: Text.ElideRight; font.pixelSize: Theme.fontTitle; color: Theme.heading; text: parent.text }
        }
        Tag { icon: "folder"; text: root.folderName; most: root.artist !== "" ? 110 : 270 }
        Tag { icon: "artist"; text: root.artist; most: 110 }
    }
    BarButton { cx: 360; cy: 311; name: "lists"; label: qsTr("Queue"); onClicked: root.queueClicked() }
}
