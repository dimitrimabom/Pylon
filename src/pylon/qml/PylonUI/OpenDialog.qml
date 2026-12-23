import QtQuick
import Pylon

// « Open Network Stream » : une ou plusieurs adresses, enregistrées dans une playlist puis lues.
PDialog {
    id: root
    signal streams(string text, string name)

    title: qsTr("Open Network Stream")
    height: 631 * Theme.s
    canSave: url.text.trim() !== ""
    onAboutToShow: { url.text = ""; name.text = "" }
    onOpened: url.focusInput()
    onSaved: root.streams(url.text, name.text)

    component Line: PText { x: 20 * Theme.s; property real cy: 0; y: Math.round(cy * Theme.s - height / 2) }
    Line { cy: 86.5; text: qsTr("Network URL"); font.pixelSize: Theme.fontTitle; color: Theme.title }
    Line { cy: 117; text: qsTr("You can enter multiple links to load."); color: Theme.textDim }
    PTextField { id: url; x: 20 * Theme.s; y: 150 * Theme.s; width: 1008 * Theme.s; height: 194 * Theme.s; multiline: true; placeholder: qsTr("e.g., https://www.example.com/stream.avi") }
    Rectangle { x: 20 * Theme.s; y: 363 * Theme.s; width: 1008 * Theme.s; height: 2 * Theme.s; color: Theme.dialogRule }
    Line { id: head; cy: 398.5; text: qsTr("Playlist Name"); font.pixelSize: Theme.fontTitle; color: Theme.title }
    PText { x: head.x + head.width + 5 * Theme.s; y: head.y; text: qsTr("(optional)"); font.pixelSize: Theme.fontTitle; color: Theme.textDim }
    Line { cy: 429; text: qsTr("The playlist will be saved and displayed with this title."); color: Theme.textDim }
    PTextField { id: name; x: 20 * Theme.s; y: 464 * Theme.s; width: 1008 * Theme.s; height: 37 * Theme.s; placeholder: qsTr("e.g., Favorite TV Channels"); onAccepted: if (root.canSave) { root.saved(); root.close() } }
}
