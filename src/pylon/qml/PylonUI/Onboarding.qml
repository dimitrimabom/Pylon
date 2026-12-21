import QtQuick
import QtQuick.Dialogs
import Pylon

// Premier lancement : bienvenue + dossier, thème + couleur, raccourcis (3 écrans du design).
Rectangle {
    id: root
    property int step: 0
    signal finished
    color: "#0e0e0e"
    z: 150
    MouseArea { anchors.fill: parent; hoverEnabled: true }   // bloque ce qui est dessous

    // le design de ces écrans est plus « gros » que celui du lecteur : on agrandit tout le contenu avec la fenêtre
    readonly property real k: Math.max(1, root.width / 950)
    Item {
        id: inner
        width: root.width / root.k
        height: root.height / root.k
        scale: root.k
        transformOrigin: Item.TopLeft

    readonly property color fg: "#d8d8d8"
    readonly property color dim: "#8f8f8f"
    property string folder: ""

    component Btn: Rectangle {
        property string label
        property bool primary: false
        signal clicked
        width: 50 * Theme.s; height: 17 * Theme.s; radius: 3 * Theme.s
        color: primary ? Theme.accent : (ma.containsMouse ? "#2a2a2a" : "#1c1c1c")
        Text { anchors.centerIn: parent; text: parent.label; font.pixelSize: Theme.textPx(7.8); font.bold: parent.primary
               color: parent.primary ? Theme.accentText : "#9a9a9a" }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }
    component Key: Rectangle {
        property string label
        height: 20 * Theme.s; width: Math.max(20 * Theme.s, t.implicitWidth + 14 * Theme.s)
        radius: 4 * Theme.s; color: "#222222"; border.color: "#363636"
        Text { id: t; anchors.centerIn: parent; text: parent.label; color: "#d0d0d0"; font.pixelSize: Theme.textPx(7.8) }
    }

    // --- 0 : bienvenue ---
    Item {
        anchors.fill: parent; visible: root.step === 0
        Icon { id: logo; x: (parent.width - width) / 2; y: parent.height * 0.12; vw: 120; vh: 120; scale: 0.55; transformOrigin: Item.Top
               strokeWidth: 7; strokePath: Glyphs.pylon; color: Theme.accent }
        Text { y: parent.height * 0.40; width: parent.width; horizontalAlignment: Text.AlignHCenter
               text: "Welcome to Pylon!"; color: inner.fg; font.pixelSize: Theme.textPx(17); font.weight: Font.Light }
        Text { x: parent.width * 0.23; y: parent.height * 0.52; width: parent.width * 0.54; wrapMode: Text.WordWrap
               text: "Pylon is a media player for your videos and music. It plays most multimedia files and keeps your library, playlists and progress in one place."
               color: inner.dim; font.pixelSize: Theme.textPx(8.6); lineHeight: 1.4 }
        Text { x: parent.width * 0.23; y: parent.height * 0.68; text: "Choose a Media Folder to get started with"; color: inner.dim; font.pixelSize: Theme.textPx(7.4) }
        Rectangle {
            x: parent.width * 0.23; y: parent.height * 0.72; width: parent.width * 0.43; height: 21 * Theme.s
            radius: 3 * Theme.s; color: "#090909"; border.color: "#1c1c1c"
            Text { x: 9 * Theme.s; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideMiddle; width: parent.width - 18 * Theme.s
                   text: inner.folder || "~/Videos"; color: inner.folder ? inner.fg : "#cfcfcf"; font.pixelSize: Theme.textPx(8.4) }
        }
        Btn { x: parent.width * 0.67; y: parent.height * 0.72; width: 62 * Theme.s; height: 21 * Theme.s; label: "Browse"; onClicked: dlg.open() }
        Btn { anchors.right: parent.right; anchors.rightMargin: parent.width * 0.075; anchors.bottom: parent.bottom
              anchors.bottomMargin: parent.height * 0.08; label: "Next"; primary: true
              onClicked: { if (inner.folder !== "") Library.addFolder(inner.folder); root.step = 1 } }
    }
    FolderDialog { id: dlg; onAccepted: inner.folder = selectedFolder.toString().replace("file:///", "") }

    // --- 1 : thème et couleur ---
    Item {
        anchors.fill: parent; visible: root.step === 1
        Text { y: parent.height * 0.22; width: parent.width; horizontalAlignment: Text.AlignHCenter
               text: "Select your preferred theme and color."; color: inner.dim; font.pixelSize: Theme.textPx(11.5) }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.38; spacing: 56 * Theme.s
            Repeater {
                model: [{ id: "light", n: "Light" }, { id: "dark", n: "Dark" }, { id: "system", n: "System" }]
                Column {
                    spacing: 14 * Theme.s
                    Rectangle {
                        width: 70 * Theme.s; height: 70 * Theme.s; radius: 8 * Theme.s; color: "transparent"
                        border.width: Settings.data.theme === modelData.id ? 3 : 0; border.color: Theme.accent
                        Rectangle {
                            anchors.centerIn: parent; width: 62 * Theme.s; height: 62 * Theme.s; radius: 6 * Theme.s
                            color: modelData.id === "light" ? "#b0b0b0" : "#232323"
                            clip: true
                            Rectangle { visible: modelData.id === "system"; anchors.right: parent.right; width: parent.width * 0.55; height: parent.height; color: "#b0b0b0" }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("theme", modelData.id) }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.n; color: inner.dim; font.pixelSize: Theme.textPx(8.4) }
                }
            }
        }
        Row {
            x: parent.width * 0.04; anchors.bottom: parent.bottom; anchors.bottomMargin: parent.height * 0.07; spacing: 20 * Theme.s
            Repeater {
                model: Theme.accents
                Rectangle {
                    readonly property bool sel: Qt.colorEqual(Theme.accent, modelData.value)
                    width: 30 * Theme.s; height: width; radius: width / 2; color: "transparent"
                    border.width: sel ? 2 : 0; border.color: Qt.darker(modelData.value, 2)
                    Rectangle { anchors.centerIn: parent; width: 24 * Theme.s; height: width; radius: width / 2; color: modelData.value
                                opacity: parent.sel ? 1 : 0.55 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("accent", modelData.value.toString()) }
                }
            }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: parent.width * 0.075; anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.08; spacing: 8 * Theme.s
            Btn { label: "Back"; onClicked: root.step = 0 }
            Btn { label: "Next"; primary: true; onClicked: root.step = 2 }
        }
    }

    // --- 2 : raccourcis ---
    Item {
        anchors.fill: parent; visible: root.step === 2
        Text { y: parent.height * 0.07; width: parent.width; horizontalAlignment: Text.AlignHCenter
               text: "Learn the basic keyboard shortcuts."; color: inner.dim; font.pixelSize: Theme.textPx(11.5) }
        Grid {
            x: parent.width * 0.06; y: parent.height * 0.19; columns: 2; columnSpacing: parent.width * 0.06; rowSpacing: 17 * Theme.s
            Repeater {
                model: [
                    ["Play / Pause", ["Space"]], ["Toggle Fullscreen", ["F"]],
                    ["Seek Backward / Forward", ["←", "→"]], ["Increase / Decrease Volume", ["↑", "↓"]],
                    ["Mute", ["M"]], ["Open a File", ["Ctrl", "O"]],
                    ["Switch Theme", ["L"]]
                ]
                Row {
                    width: inner.width * 0.44; height: 24 * Theme.s
                    Text { width: parent.width * 0.52; anchors.verticalCenter: parent.verticalCenter; text: modelData[0]; color: inner.dim; font.pixelSize: Theme.textPx(8.2) }
                    Row {
                        spacing: 5 * Theme.s; anchors.verticalCenter: parent.verticalCenter
                        Repeater { model: modelData[1]; Key { label: modelData } }
                    }
                }
            }
        }
        Text { x: parent.width * 0.06; anchors.bottom: parent.bottom; anchors.bottomMargin: parent.height * 0.085
               text: "Find the full list in the settings."; color: inner.dim; font.pixelSize: Theme.textPx(8) }
        Row {
            anchors.right: parent.right; anchors.rightMargin: parent.width * 0.075; anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * 0.08; spacing: 8 * Theme.s
            Btn { label: "Back"; onClicked: root.step = 1 }
            Btn { label: "Finish"; primary: true; onClicked: { Settings.set("onboarded", true); root.finished() } }
        }
    }
}
}
