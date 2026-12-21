import QtQuick
import Pylon

// File de lecture (touche Q) : clic = lire, glisser = réordonner, ✕ = retirer.
Rectangle {
    id: root
    color: Theme.windowBg
    width: 238 * Theme.s
    clip: true
    property var items: []
    readonly property int rev: Player.queueRev
    onRevChanged: items = Player.queueItems()
    onVisibleChanged: if (visible) items = Player.queueItems()
    readonly property real rowH: 30 * Theme.s

    Text { id: head; x: 12 * Theme.s; y: 10 * Theme.s; text: "Queue (" + root.items.length + ")"; color: Theme.libBright; font.pixelSize: Theme.textPx(8.6); font.weight: Font.Medium }
    Rectangle { y: 34 * Theme.s; width: parent.width; height: 1; color: Theme.divider }

    Flickable {
        id: fl
        y: 38 * Theme.s; width: parent.width; height: parent.height - y
        contentHeight: list.height + 10 * Theme.s; clip: true
        Item {
            id: list
            width: parent.width; height: root.items.length * root.rowH
            Repeater {
                model: root.items
                Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    property bool dragging: false
                    width: list.width - 12 * Theme.s; x: 6 * Theme.s; height: root.rowH - 2 * Theme.s; radius: 3 * Theme.s
                    y: dragging ? dragY : index * root.rowH
                    property real dragY: 0
                    z: dragging ? 5 : 1
                    color: modelData[2] ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.2) : (ma.containsMouse || dragging ? Theme.popupHover : "transparent")
                    Text { x: 8 * Theme.s; width: 24 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: row.index + 1; color: Theme.textDim; font.pixelSize: Theme.textPx(7.4) }
                    Text { x: 30 * Theme.s; width: parent.width - 58 * Theme.s; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter
                           text: row.modelData[1]; color: row.modelData[2] ? Theme.accent : Theme.text; font.pixelSize: Theme.textPx(7.8) }
                    Text { visible: !row.modelData[2]; anchors.right: parent.right; anchors.rightMargin: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "✕"; color: Theme.textDim; font.pixelSize: Theme.textPx(7.8)
                           MouseArea { anchors.fill: parent; anchors.margins: -5 * Theme.s; cursorShape: Qt.PointingHandCursor; onClicked: Player.removeFromQueue(row.index) } }
                    MouseArea {
                        id: ma
                        anchors.fill: parent; anchors.rightMargin: 26 * Theme.s; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        property real startY: 0
                        property bool moved: false
                        onPressed: (m) => { startY = m.y; moved = false }
                        onPositionChanged: (m) => {
                            if (!pressed) return
                            if (Math.abs(m.y - startY) > 4 * Theme.s) { moved = true; row.dragging = true }
                            if (row.dragging) row.dragY = Math.max(0, Math.min(list.height - root.rowH, row.index * root.rowH + (m.y - startY)))
                        }
                        onReleased: {
                            if (row.dragging) {
                                var to = Math.max(0, Math.min(root.items.length - 1, Math.round(row.dragY / root.rowH)))
                                row.dragging = false
                                Player.moveInQueue(row.index, to)
                            }
                        }
                        onClicked: if (!moved) Player.playIndex(row.index)
                    }
                }
            }
        }
    }
}
