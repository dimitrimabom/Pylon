import QtQuick

// Barre latérale de la bibliothèque (panneau 117 unités de large, lignes de 27 unités).
Rectangle {
    id: root
    property string current: "home"
    signal navigate(string section)
    signal addClicked
    signal networkClicked

    color: Theme.sideBg
    radius: 4 * Theme.s
    implicitWidth: 117 * Theme.s

    readonly property var entries: [
        { id: "home", label: "Home", glyph: Glyphs.home, ready: true },
        { id: "videos", label: "Videos", glyph: Glyphs.videos, ready: true },
        { id: "music", label: "Music", glyph: Glyphs.music, ready: true },
        { id: "network", label: "Network", glyph: Glyphs.network, ready: true },
        { id: "playlists", label: "Playlists", glyph: Glyphs.playlists, ready: true },
        { id: "recent", label: "Recent", glyph: Glyphs.recent, ready: true }
    ]

    component Row: Item {
        id: row
        property string label
        property string glyph
        property bool active: false
        property bool ready: true
        signal tap
        width: root.width
        height: 27 * Theme.s
        Icon {
            x: 12 * Theme.s
            anchors.verticalCenter: parent.verticalCenter
            vw: 16; vh: 16
            strokeWidth: 1.2
            strokePath: row.glyph
            color: row.active ? Theme.accent : (ma.containsMouse && row.ready ? Theme.libBright : Theme.libText)
        }
        Text {
            x: 36 * Theme.s
            anchors.verticalCenter: parent.verticalCenter
            text: row.label
            font.pixelSize: Theme.textPx(7.6)
            color: row.active ? Theme.libBright : (row.ready ? Theme.libText : Theme.textDim)
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            enabled: row.ready
            cursorShape: Qt.PointingHandCursor
            onClicked: row.tap()
        }
    }

    Column {
        y: 10 * Theme.s
        Repeater {
            model: root.entries
            delegate: Row {
                label: modelData.label
                glyph: modelData.glyph
                ready: modelData.ready
                active: root.current === modelData.id
                onTap: modelData.id === "network" ? root.networkClicked() : root.navigate(modelData.id)
            }
        }
        Row { label: "Add item"; glyph: Glyphs.add; onTap: root.addClicked() }
    }
}
