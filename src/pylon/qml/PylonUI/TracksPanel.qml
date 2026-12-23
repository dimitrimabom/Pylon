import QtQuick
import Pylon

// Pistes de la vidéo, sorties audio, fichiers de sous-titres. tracks : [{ id, name, current, external }]
Column {
    id: root
    property string kind: "video"
    readonly property bool roams: true
    property var tracks: []
    property var devices: []
    signal picked(int id)
    signal devicePicked(string id)
    signal refresh
    signal edit
    signal add
    component Title: Item { property string text: ""; property real cy: 0; width: 400 * Theme.s
        PText { x: 28 * Theme.s; y: Math.round((parent.cy - 1) * Theme.s - height / 2); text: parent.text; color: Theme.textDim } }
    component Line: Item {
        id: line
        property string text: ""
        property bool on: false
        signal clicked
        width: 400 * Theme.s; height: 44 * Theme.s
        Rectangle { x: 12 * Theme.s; y: 2 * Theme.s; width: 376 * Theme.s; height: 40 * Theme.s; radius: Theme.radiusInner; color: Theme.menuHover; visible: area.containsMouse }
        SvgIcon { visible: line.on; x: 24 * Theme.s; y: 10 * Theme.s; name: "check_active" }
        PText { x: 62 * Theme.s; width: 310 * Theme.s; elide: Text.ElideRight; y: Math.round(22 * Theme.s - height / 2); text: line.text; color: Theme.heading }
        Tap { id: area; anchors.fill: parent; role: Accessible.RadioButton; label: line.text; on: line.on; onTapped: line.clicked() }
    }
    Title { text: qsTr("Embedded Tracks"); cy: 32; height: 56 * Theme.s }
    Repeater {
        model: root.tracks.filter(t => !t.external)
        Line { required property var modelData; text: modelData.name; on: modelData.current; onClicked: root.picked(modelData.id) }
    }
    Item { visible: root.kind !== "video"; width: 1; height: 12.5 * Theme.s }
    PanelRule { visible: root.kind === "audio" }
    Title {
        visible: root.kind !== "video"
        text: root.kind === "audio" ? qsTr("Output Device") : qsTr("External Tracks"); cy: 31.5; height: 56.5 * Theme.s
        BarButton { visible: root.kind === "audio"; cx: 360; cy: 31.5; name: "refresh"; tint: Theme.textDim; label: qsTr("Refresh output devices"); onClicked: root.refresh() }
        BarButton { visible: root.kind === "subs"; cx: 316; cy: 31.5; name: "edit"; tint: Theme.textDim; label: qsTr("Edit subtitle timing"); onClicked: root.edit() }
        BarButton { visible: root.kind === "subs"; cx: 360; cy: 31.5; name: "add"; tint: Theme.textDim; label: qsTr("Add subtitles"); onClicked: root.add() }
    }
    Repeater {
        model: root.kind === "audio" ? root.devices : (root.kind === "subs" ? root.tracks.filter(t => t.external) : [])
        Line { required property var modelData; text: modelData.name; on: modelData.current; onClicked: root.kind === "audio" ? root.devicePicked(modelData.id) : root.picked(modelData.id) }
    }
}
