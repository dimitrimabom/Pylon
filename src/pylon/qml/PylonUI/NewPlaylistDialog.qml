import QtQuick
import QtQuick.Shapes
import QtQuick.Dialogs
import Pylon

// « New Playlist » : nom, vignette et fichiers (glissés dans la zone ou choisis).
PDialog {
    id: root
    property var files: []
    property string thumb: ""
    signal created(int id)

    title: qsTr("New Playlist")
    width: 713 * Theme.s; height: 589 * Theme.s
    canSave: name.text.trim() !== ""
    function start(list) { files = list; thumb = ""; name.text = ""; open() }
    function add(urls) {
        var l = files.slice()
        for (var i = 0; i < urls.length; i++) for (var p of Library.mediaOf(urls[i].toString())) if (l.indexOf(p) < 0) l.push(p)
        files = l
    }
    onOpened: name.focusInput()
    onSaved: root.created(Library.createPlaylist(name.text, files, thumb))

    component Line: PText { x: 20 * Theme.s; property real cy: 0; y: Math.round(cy * Theme.s - height / 2) }
    component Plus: Rectangle {
        property bool hot: false
        height: 30 * Theme.s; radius: Theme.radiusInner; color: hot ? Theme.controlHover : Theme.addBg
        SvgIcon { name: "add"; anchors.centerIn: parent }
    }
    Line { cy: 86.5; text: qsTr("Playlist Details"); font.pixelSize: Theme.fontTitle; color: Theme.title }
    Line { cy: 117; text: qsTr("The playlist will be saved and displayed with this title and thumbnail."); color: Theme.textDim }
    PTextField { id: name; x: 20 * Theme.s; y: 152 * Theme.s; width: 541 * Theme.s; height: 37 * Theme.s; placeholder: qsTr("e.g., Favorite Videos"); onAccepted: if (root.canSave) { root.saved(); root.close() } }
    Rectangle {
        x: 581 * Theme.s; y: 79 * Theme.s; width: 112 * Theme.s; height: width
        radius: Theme.radius; color: Theme.fieldBorder
        Rectangle {
            anchors.fill: parent; anchors.margins: Theme.border; radius: Theme.radiusInner; color: Theme.track
            Image { anchors.fill: parent; source: root.thumb; fillMode: Image.PreserveAspectCrop; sourceSize.height: 220; asynchronous: true }
        }
        Plus { visible: root.thumb === "" || thumbArea.containsMouse; x: 41 * Theme.s; y: 41 * Theme.s; width: height; hot: thumbArea.containsMouse }
        Tap { id: thumbArea; anchors.fill: parent; label: qsTr("Choose a thumbnail"); onTapped: pickThumb.open() }
        DropArea { anchors.fill: parent; onDropped: (d) => { if (d.hasUrls) root.thumb = d.urls[0].toString() } }
    }
    Rectangle { x: 20 * Theme.s; y: 210 * Theme.s; width: 673 * Theme.s; height: 2 * Theme.s; color: Theme.dialogRule }
    Line { cy: 245.5; text: qsTr("Select Files"); font.pixelSize: Theme.fontTitle; color: Theme.title }
    Line { cy: 276; text: qsTr("These files will be added to the playlist."); color: Theme.textDim }

    Rectangle {
        id: zone
        x: 20 * Theme.s; y: 309 * Theme.s; width: 673 * Theme.s; height: 186 * Theme.s
        color: Theme.track; radius: Theme.radiusInner
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: drop.containsDrag ? Theme.accent : Theme.dropEdge
                strokeWidth: Theme.border; strokeStyle: ShapePath.DashLine; dashPattern: [2, 2]; capStyle: ShapePath.FlatCap
                fillColor: "transparent"
                PathRectangle { x: Theme.s; y: Theme.s; width: zone.width - 2 * Theme.s; height: zone.height - 2 * Theme.s; radius: 3 * Theme.s }
            }
        }
        PText {
            anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: -4 * Theme.s; y: Math.round(68 * Theme.s - height / 2)
            text: root.files.length === 0 ? qsTr("Drag files into the box or click here to select files.") : root.files.length === 1 ? qsTr("1 file selected") : qsTr("%1 files selected").arg(root.files.length)
            color: root.files.length ? Theme.title : Theme.textFaint
        }
        Plus { x: 291 * Theme.s; y: 96 * Theme.s; width: 84 * Theme.s; hot: area.containsMouse }
        DropArea { id: drop; anchors.fill: parent; onDropped: (d) => { if (d.hasUrls) root.add(d.urls) } }
        Tap { id: area; anchors.fill: parent; label: qsTr("Select Files"); onTapped: pick.open() }
    }
    FileDialog {
        id: pick
        title: qsTr("Select Files")
        fileMode: FileDialog.OpenFiles
        nameFilters: [qsTr("Videos and music") + " (" + mediaGlobs + ")", qsTr("All files") + " (*)"]
        onAccepted: root.add(selectedFiles)
    }
    FileDialog {
        id: pickThumb
        title: qsTr("Choose a thumbnail")
        nameFilters: [qsTr("Images") + " (*.jpg *.jpeg *.png *.webp *.bmp)"]
        onAccepted: root.thumb = selectedFile.toString()
    }
}
