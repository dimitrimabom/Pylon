import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import Pylon

// « Add Subtitles » du design : chaque vidéo du dossier est reliée à son fichier .srt.
Popup {
    id: root
    property string folder: ""
    property var pairs: []

    function openFor(path) { folder = path; pairs = Library.matchSubtitles(path, []); open() }

    modal: true
    popupType: Popup.Item
    z: 200
    width: 520 * Theme.s
    height: 380 * Theme.s
    padding: 0
    closePolicy: Popup.CloseOnEscape
    x: parent ? (parent.width - width) / 2 : 0
    y: parent ? (parent.height - height) / 2 : 0
    Overlay.modal: Rectangle { color: "#99000000" }
    background: Rectangle { color: "#1c1c1c"; radius: 6 * Theme.s; border.color: "#333333" }

    Rectangle {
        width: parent.width; height: 29 * Theme.s; color: "#0e0e0e"; radius: 6 * Theme.s
        Rectangle { y: parent.height - 6 * Theme.s; width: parent.width; height: 6 * Theme.s; color: parent.color }
        Text { x: 11 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "Add Subtitles"; color: "#bdbdbd"; font.pixelSize: Theme.textPx(7.8) }
        IconButton { anchors.right: parent.right; anchors.rightMargin: 11 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                     vw: 8; vh: 8; strokePath: Glyphs.close; onClicked: root.close() }
    }

    // barre : choisir les .srt
    Rectangle {
        x: 8 * Theme.s; y: 36 * Theme.s; width: parent.width - 16 * Theme.s; height: 22 * Theme.s; radius: 3 * Theme.s; color: "#242424"
        Text { x: 9 * Theme.s; anchors.verticalCenter: parent.verticalCenter; color: "#9a9a9a"; font.pixelSize: Theme.textPx(8)
               text: "From Computer  —  click to choose .srt files" }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pick.open() }
    }
    FileDialog {
        id: pick
        title: "Choisir les fichiers de sous-titres"
        fileMode: FileDialog.OpenFiles
        nameFilters: ["Sous-titres (*.srt *.ass *.ssa *.sub *.vtt)", "Tous les fichiers (*)"]
        onAccepted: { var l = []; for (var i = 0; i < selectedFiles.length; i++) l.push(selectedFiles[i].toString()); root.pairs = Library.matchSubtitles(root.folder, l) }
    }

    ListView {
        x: 8 * Theme.s; y: 66 * Theme.s; width: parent.width - 16 * Theme.s; height: parent.height - 66 * Theme.s - 40 * Theme.s
        clip: true; model: root.pairs
        delegate: Item {
            width: ListView.view.width; height: 20 * Theme.s
            Text { x: 6 * Theme.s; width: parent.width * 0.42; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter
                   text: modelData.name; color: "#9a9a9a"; font.pixelSize: Theme.textPx(7.8) }
            Rectangle { x: parent.width * 0.45; width: parent.width * 0.1; height: 1; anchors.verticalCenter: parent.verticalCenter; color: "#3a3a3a" }
            Text { x: parent.width * 0.58; width: parent.width * 0.4; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter
                   text: modelData.srtName !== "" ? modelData.srtName : "—"; color: modelData.srtName !== "" ? "#c8c8c8" : "#555"; font.pixelSize: Theme.textPx(7.8) }
        }
    }

    Rectangle {
        x: 10 * Theme.s; y: parent.height - 30 * Theme.s; width: 58 * Theme.s; height: 19 * Theme.s; radius: 3 * Theme.s
        color: cm.containsMouse ? "#2e2e2e" : "#242424"
        Text { anchors.centerIn: parent; text: "Cancel"; color: "#bdbdbd"; font.pixelSize: Theme.textPx(7.8) }
        MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.close() }
    }
    Rectangle {
        x: parent.width - width - 10 * Theme.s; y: parent.height - 30 * Theme.s; width: 58 * Theme.s; height: 19 * Theme.s; radius: 3 * Theme.s
        color: Theme.accent
        Text { anchors.centerIn: parent; text: "Save"; color: Theme.accentText; font.bold: true; font.pixelSize: Theme.textPx(7.8) }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Library.saveSubtitles(root.pairs); root.close() } }
    }
}
