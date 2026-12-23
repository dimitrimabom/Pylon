import QtQuick
import QtQuick.Controls.Basic

// Fenêtre centrée : en-tête de 50 avec croix, contenu libre, Cancel à gauche et Save à droite. Échap ferme.
Popup {
    id: root
    property string title: ""
    property real titleSize: Theme.fontBase
    property color titleColor: Theme.text
    property real titleX: 19 * Theme.s
    property real closeMargin: 13 * Theme.s
    property real headHeight: 50 * Theme.s
    property bool buttons: true
    property bool canSave: true
    property color fill: Theme.dialogBg
    property string saveText: qsTr("Save")
    property string cancelText: qsTr("Cancel")
    default property alias body: content.data
    signal saved

    popupType: Popup.Item
    width: 1048 * Theme.s
    height: 631 * Theme.s
    x: parent ? Math.round((parent.width - width) / 2) : 0
    y: parent ? Math.round((parent.height - height) / 2) : 0
    scale: parent ? Math.min(1, parent.width / width, parent.height / height) : 1     // fenêtre plus petite que le dialogue : il rétrécit
    padding: 0
    modal: true
    dim: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    Overlay.modal: Rectangle { color: Theme.dim }

    background: Rectangle { color: root.fill; radius: 12 * Theme.s }
    contentItem: Item {
        id: page
        FocusKeys { active: root.visible; home: page }
        Item { id: content; anchors.fill: parent }
        Rectangle {
            z: -1
            width: parent.width; height: root.headHeight
            color: Theme.header
            topLeftRadius: 12 * Theme.s; topRightRadius: 12 * Theme.s
        }
        PText { x: root.titleX; height: 50 * Theme.s; text: root.title; font.pixelSize: root.titleSize; color: root.titleColor }
        SvgIcon {
            anchors.right: parent.right; anchors.rightMargin: root.closeMargin
            y: 13 * Theme.s
            name: "close"
            color: closeArea.containsMouse ? Theme.icoHover : Theme.ico
            Tap { id: closeArea; anchors.fill: parent; anchors.margins: -6 * Theme.s; label: qsTr("Close"); onTapped: root.close() }
        }
        PButton {
            visible: root.buttons
            x: 20 * Theme.s; anchors.bottom: parent.bottom; anchors.bottomMargin: 20 * Theme.s
            text: root.cancelText
            fill: Theme.windowBg
            onClicked: root.close()
        }
        PButton {
            visible: root.buttons
            kind: "save"; enabled: root.canSave
            anchors.right: parent.right; anchors.rightMargin: 20 * Theme.s
            anchors.bottom: parent.bottom; anchors.bottomMargin: 20 * Theme.s
            text: root.saveText
            onClicked: { root.saved(); root.close() }
        }
    }
}
