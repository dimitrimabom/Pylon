import QtQuick
import QtQuick.Controls.Basic
import Pylon

// « Ouvrir… » : fichier, flux réseau (URL), liste M3U, presse-papiers.
Popup {
    id: root
    signal openFile
    signal openUrl(string url)
    signal openList

    modal: true
    popupType: Popup.Item
    z: 200
    width: 417 * Theme.s
    height: 190 * Theme.s
    padding: 0
    closePolicy: Popup.CloseOnEscape
    x: parent ? (parent.width - width) / 2 : 0
    y: parent ? (parent.height - height) / 2 : 0
    onAboutToShow: urlField.text = ""
    onOpened: urlField.forceActiveFocus()
    function go() { var u = urlField.text.trim(); if (u !== "") { close(); openUrl(u) } }

    Overlay.modal: Rectangle { color: "#99000000" }
    background: Rectangle { color: "#262626"; radius: 6 * Theme.s; border.color: "#333333" }

    component Btn: Rectangle {
        property string label
        property bool primary: false
        signal clicked
        implicitWidth: bt.implicitWidth + 20 * Theme.s; height: 22 * Theme.s; radius: 3 * Theme.s
        color: primary ? Theme.accent : (bm.containsMouse ? "#3a3a3a" : "#333333")
        Text { id: bt; anchors.centerIn: parent; text: parent.label; color: parent.primary ? "#0b1620" : "#d0d0d0"; font.pixelSize: Theme.textPx(7.8) }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    Rectangle {
        width: parent.width; height: 29 * Theme.s; color: "#0e0e0e"; radius: 6 * Theme.s
        Rectangle { y: parent.height - 6 * Theme.s; width: parent.width; height: 6 * Theme.s; color: parent.color }
        Text { x: 11 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "Open"; color: "#bdbdbd"; font.pixelSize: Theme.textPx(7.8) }
        IconButton {
            anchors.right: parent.right; anchors.rightMargin: 11 * Theme.s; anchors.verticalCenter: parent.verticalCenter
            vw: 8; vh: 8; strokePath: Glyphs.close; onClicked: root.close()
        }
    }

    Text { x: 12 * Theme.s; y: 40 * Theme.s; text: "Network stream"; color: "#cfcfcf"; font.pixelSize: Theme.textPx(9) }
    Text { x: 12 * Theme.s; y: 58 * Theme.s; text: "Paste a link (http, https, rtsp, mms…) to a video, audio or live stream."; color: "#6c6c6c"; font.pixelSize: Theme.textPx(7.4) }
    Rectangle {
        x: 12 * Theme.s; y: 76 * Theme.s; width: parent.width - 24 * Theme.s; height: 22 * Theme.s
        radius: 3 * Theme.s; color: "#0e0e0e"; border.color: urlField.activeFocus ? Theme.accent : "#1a1a1a"
        TextInput {
            id: urlField
            x: 8 * Theme.s; width: parent.width - 16 * Theme.s; anchors.verticalCenter: parent.verticalCenter
            color: "#d8d8d8"; font.pixelSize: Theme.textPx(7.8); clip: true; selectByMouse: true
            onAccepted: root.go()
            Text { visible: !urlField.text; text: "https://example.com/video.mp4"; color: "#555555"; font: urlField.font }
        }
    }
    Row {
        x: 12 * Theme.s; y: 108 * Theme.s; spacing: 6 * Theme.s
        Btn { label: "Paste"; onClicked: { urlField.text = ""; urlField.paste(); urlField.forceActiveFocus() } }
        Btn { label: "Open file…"; onClicked: { root.close(); root.openFile() } }
        Btn { label: "Open playlist (.m3u)…"; onClicked: { root.close(); root.openList() } }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: 12 * Theme.s
        y: parent.height - 34 * Theme.s; spacing: 6 * Theme.s
        Btn { label: "Cancel"; onClicked: root.close() }
        Btn { label: "Play"; primary: true; onClicked: root.go() }
    }
}
