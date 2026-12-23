import QtQuick

// « About Pylon » : fenêtre absente du design, faite avec ses composants.
PDialog {
    property string version: ""
    property string engine: ""
    title: qsTr("About Pylon")
    buttons: false
    width: 520 * Theme.s; height: 300 * Theme.s
    Item {
        x: parent.width / 2; y: 112 * Theme.s
        Icon { x: -60 * Theme.u * scale; y: -59 * Theme.u * scale; vw: 120; vh: 120; scale: 64 / 1.711 / 108; transformOrigin: Item.TopLeft
               strokePath: Glyphs.pylon; strokeWidth: 8; color: Theme.accent }
    }
    Column {
        y: 164 * Theme.s; width: parent.width; spacing: 8 * Theme.s
        PText { anchors.horizontalCenter: parent.horizontalCenter; text: "Pylon " + version; font.pixelSize: Theme.fontTitle; color: Theme.title }
        PText { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Plays with libVLC %1").arg(engine); color: Theme.textDim }
        PText { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Design: VLC Redesign by juxtopposed"); color: Theme.textDim }
    }
}
