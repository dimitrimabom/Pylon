import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Shapes
import QtQuick.Dialogs
import Pylon

// Fenêtre « New Playlist » du design : nom, puis fichiers (glisser-déposer ou parcourir), Cancel / Save.
Popup {
    id: root
    property var files: []
    signal created(int id)

    modal: true
    popupType: Popup.Item
    z: 200
    width: 417 * Theme.s
    height: 344 * Theme.s
    padding: 0
    closePolicy: Popup.CloseOnEscape
    x: parent ? (parent.width - width) / 2 : 0
    y: parent ? (parent.height - height) / 2 : 0
    onAboutToShow: { nameField.text = ""; files = [] }
    onOpened: nameField.forceActiveFocus()

    Overlay.modal: Rectangle { color: "#99000000" }
    background: Rectangle { color: "#262626"; radius: 6 * Theme.s; border.color: "#333333" }

    // barre de titre
    Rectangle {
        width: parent.width; height: 29 * Theme.s
        color: "#0e0e0e"; radius: 6 * Theme.s
        Rectangle { y: parent.height - 6 * Theme.s; width: parent.width; height: 6 * Theme.s; color: parent.color }
        Text { x: 11 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "New Playlist"; color: "#bdbdbd"; font.pixelSize: Theme.textPx(7.8) }
        IconButton {
            anchors.right: parent.right; anchors.rightMargin: 11 * Theme.s
            anchors.verticalCenter: parent.verticalCenter
            vw: 8; vh: 8; strokePath: Glyphs.close
            onClicked: root.close()
        }
    }

    Text { x: 12 * Theme.s; y: 40 * Theme.s; text: "Playlist Details"; color: "#cfcfcf"; font.pixelSize: Theme.textPx(9) }
    Text { x: 12 * Theme.s; y: 58 * Theme.s; text: "The playlist will be saved and displayed with this title and thumbnail."; color: "#6c6c6c"; font.pixelSize: Theme.textPx(7.4) }
    Rectangle {
        x: 12 * Theme.s; y: 76 * Theme.s
        width: parent.width - 24 * Theme.s; height: 20 * Theme.s
        radius: 3 * Theme.s; color: "#0e0e0e"; border.color: nameField.activeFocus ? Theme.accent : "#1a1a1a"
        TextInput {
            id: nameField
            x: 8 * Theme.s; width: parent.width - 16 * Theme.s
            anchors.verticalCenter: parent.verticalCenter
            color: "#d8d8d8"; font.pixelSize: Theme.textPx(7.8); clip: true
            Text { visible: !nameField.text; text: "e.g., Favorite Videos"; color: "#555555"; font: nameField.font }
        }
    }

    Text { x: 12 * Theme.s; y: 118 * Theme.s; text: "Select Files"; color: "#cfcfcf"; font.pixelSize: Theme.textPx(9) }
    Text { x: 12 * Theme.s; y: 136 * Theme.s; text: "These files will be added to the playlist."; color: "#6c6c6c"; font.pixelSize: Theme.textPx(7.4) }

    Item {
        id: zone
        x: 12 * Theme.s; y: 154 * Theme.s
        width: parent.width - 24 * Theme.s; height: 130 * Theme.s
        Rectangle { anchors.fill: parent; color: "#0e0e0e"; radius: 2 * Theme.s }
        Shape {
            anchors.fill: parent
            ShapePath {
                strokeColor: drop.containsDrag ? Theme.accent : "#3a3a3a"
                strokeWidth: 1; strokeStyle: ShapePath.DashLine; dashPattern: [3, 3]
                fillColor: "transparent"
                startX: 0.5; startY: 0.5
                PathLine { x: zone.width - 0.5; y: 0.5 }
                PathLine { x: zone.width - 0.5; y: zone.height - 0.5 }
                PathLine { x: 0.5; y: zone.height - 0.5 }
                PathLine { x: 0.5; y: 0.5 }
            }
        }
        Column {
            anchors.centerIn: parent
            spacing: 8 * Theme.s
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.files.length > 0 ? root.files.length + " fichier(s) sélectionné(s)" : "Drag files into the box or click here to select files."
                color: root.files.length > 0 ? "#d8d8d8" : "#555555"
                font.pixelSize: Theme.textPx(7.8)
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 46 * Theme.s; height: 17 * Theme.s; radius: 3 * Theme.s; color: "#1c1c1c"
                Icon { anchors.centerIn: parent; vw: 16; vh: 16; scale: 0.7; strokeWidth: 1.2; strokePath: Glyphs.add; color: "#8f8f8f" }
            }
        }
        DropArea {
            id: drop
            anchors.fill: parent
            onDropped: (d) => {
                if (!d.hasUrls) return
                var l = root.files.slice()
                for (var i = 0; i < d.urls.length; i++) l.push(d.urls[i].toString())
                root.files = l
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pick.open() }
    }

    FileDialog {
        id: pick
        title: "Choisir des fichiers"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Vidéos et musique (*.mp4 *.mkv *.avi *.mov *.webm *.wmv *.flv *.m4v *.ts *.mp3 *.flac *.ogg *.wav *.m4a *.aac)", "Tous les fichiers (*)"]
        onAccepted: {
            var l = root.files.slice()
            for (var i = 0; i < selectedFiles.length; i++) l.push(selectedFiles[i].toString())
            root.files = l
        }
    }

    // boutons
    Rectangle {
        x: 12 * Theme.s; y: parent.height - 30 * Theme.s
        width: 58 * Theme.s; height: 19 * Theme.s; radius: 3 * Theme.s
        color: cancelMa.containsMouse ? "#2e2e2e" : "#1c1c1c"
        Text { anchors.centerIn: parent; text: "Cancel"; color: "#bdbdbd"; font.pixelSize: Theme.textPx(7.8) }
        MouseArea { id: cancelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.close() }
    }
    Rectangle {
        readonly property bool ok: nameField.text.trim() !== ""
        x: parent.width - width - 12 * Theme.s; y: parent.height - 30 * Theme.s
        width: 58 * Theme.s; height: 19 * Theme.s; radius: 3 * Theme.s
        color: ok ? Theme.accent : "#1c1c1c"
        Text { anchors.centerIn: parent; text: "Save"; color: parent.ok ? Theme.accentText : "#4a4a4a"; font.pixelSize: Theme.textPx(7.8) }
        MouseArea {
            anchors.fill: parent; enabled: parent.ok; cursorShape: Qt.PointingHandCursor
            onClicked: { root.created(Library.createPlaylist(nameField.text, root.files)); root.close() }
        }
    }
}
