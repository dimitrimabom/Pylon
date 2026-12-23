import QtCore
import QtQuick
import QtQuick.Dialogs
import QtQuick.Shapes
import Pylon

// Premier lancement : dossier, thème et couleur, raccourcis. Fenêtre de 1090 x 759 au centre, fond assombri.
Item {
    id: root
    property int step: 0
    property var host: null              // la fenêtre, pour la déplacer
    property bool showcase: false              // planche de comparaison : textes et valeurs de l'image
    signal finished
    signal refused(string text)
    z: 150
    focus: visible
    onVisibleChanged: if (visible) forceActiveFocus()
    Keys.onReturnPressed: next()
    Keys.onEnterPressed: next()

    readonly property string home: StandardPaths.writableLocation(StandardPaths.HomeLocation).toString()
    function short(url) { var u = decodeURIComponent(url.toString()), h = decodeURIComponent(home); return u.indexOf(h + "/") === 0 ? "~" + u.slice(h.length) : u.replace("file:///", "") }
    function full(t) { t = t.trim(); return t[0] === "~" ? decodeURIComponent(home).replace("file:///", "") + t.slice(1) : t }
    function next() {
        if (step === 0 && folder.text.trim() !== "" && !Library.isFolder(full(folder.text))) { refused(qsTr("This folder does not exist")); return }
        if (step < 2) { step++; forceActiveFocus(); return }
        if (folder.text.trim() !== "") Library.addFolder(full(folder.text))
        Settings.set("onboarded", true)
        finished()
    }

    // Le fond bloque tout, sauf les boutons de la fenêtre ; sa partie haute la déplace.
    Rectangle { anchors.fill: parent; color: Theme.dim; visible: !root.showcase }
    MouseArea { anchors.fill: parent; anchors.topMargin: 41 * Theme.s; anchors.margins: root.showcase ? 0 : 6; hoverEnabled: true; onWheel: (w) => w.accepted = true; onClicked: root.forceActiveFocus() }
    MouseArea {
        x: 6; y: 6; width: parent.width - 156 * Theme.s - 6; height: 41 * Theme.s - 6; hoverEnabled: true
        DragHandler { target: null; onActiveChanged: if (active && root.host) root.host.startSystemMove() }
    }

    component Label: PText { font.pixelSize: Theme.fontTitle; font.weight: Font.Light; color: Theme.heading }
    component Line: Label {                       // texte d'une ligne centré sur `cy`
        property real cy: 0
        y: Math.round(cy * Theme.s - height / 2)
    }

    Rectangle {
        id: sheet
        anchors.centerIn: parent
        width: 1090 * Theme.s; height: 759 * Theme.s
        scale: Math.min(1, root.width / width, root.height / height)
        radius: 14 * Theme.s
        color: Theme.libBg
        MouseArea { anchors.fill: parent; onClicked: root.forceActiveFocus() }

        // --- 1 : bienvenue ---
        Item {
            anchors.fill: parent
            visible: root.step === 0
            Icon {                                // le pylône à la place du cône : 124 de haut, posé sur y 248
                x: Math.round((parent.width - 120 * Theme.u * scale) / 2); y: 124 * Theme.s - 5 * Theme.u * scale
                vw: 120; vh: 120
                scale: 124 / 1.711 / 110
                transformOrigin: Item.TopLeft
                strokePath: Glyphs.pylon
                strokeWidth: 7
                color: Theme.accent
            }
            Line { cy: 305; anchors.horizontalCenter: parent.horizontalCenter; text: root.showcase ? "Welcome to VLC!" : qsTr("Welcome to Pylon!"); font.pixelSize: Theme.fontHero; color: Theme.textActive }
            Label {
                x: 248 * Theme.s; y: 362 * Theme.s; width: 595 * Theme.s
                wrapMode: Text.WordWrap; lineHeightMode: Text.FixedHeight; lineHeight: 28 * Theme.s
                text: root.showcase ? "VLC is a free and open source cross-platform multimedia player and framework that plays most multimedia files as well as DVDs, Audio CDs, VCDs, and various streaming protocols."
                                    : qsTr("Pylon is a free and open source multimedia player that plays most multimedia files as well as various streaming protocols.")
            }
            Line { x: 248 * Theme.s; cy: 508; text: qsTr("Choose a Media Folder to get started with"); font.pixelSize: Theme.fontBase; font.weight: Font.Normal; color: Theme.text }
            PTextField {
                id: folder
                naming: qsTr("Choose a Media Folder to get started with")
                x: 248 * Theme.s; y: 533 * Theme.s; width: 471 * Theme.s
                textSize: Theme.fontTitle; textColor: Theme.title
                text: root.showcase ? "~/Videos" : root.short(StandardPaths.writableLocation(StandardPaths.MoviesLocation))
                onAccepted: root.next()
            }
            PButton { x: 729 * Theme.s; y: 533 * Theme.s; width: 114 * Theme.s; height: 35 * Theme.s; text: qsTr("Browse"); fill: Theme.windowBg; textSize: Theme.fontTitle; radius: Theme.radius; weight: Font.Normal; onClicked: picker.open() }
        }

        // --- 2 : thème et couleur, sur un aperçu du lecteur ---
        Item {
            anchors.fill: parent
            visible: root.step === 1
            Rectangle {
                x: 17 * Theme.s; y: 19 * Theme.s; width: 1056 * Theme.s; height: 594 * Theme.s
                color: Theme.track
                Item {                            // le lecteur de 1920 x 1080, réduit à 55 %
                    width: 1920 * Theme.s; height: 1080 * Theme.s
                    scale: 0.55; transformOrigin: Item.TopLeft
                    TitleBar { enabled: false; width: parent.width; bare: true }
                    ControlBar { enabled: false; y: parent.height - height; width: parent.width; info: BarInfo { durationSec: 1540; position: 0.0734; timeText: "00:02:10"; volume: 0.371 } }
                }
                MouseArea { anchors.fill: parent; hoverEnabled: true }
            }
            Line { cy: 194; anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Select your preferred theme and color."); font.pixelSize: Theme.fontTrack }
            Repeater {
                model: [["light", qsTr("Light")], ["dark", qsTr("Dark")], ["system", qsTr("System")]]
                Item {
                    id: choice
                    required property var modelData
                    required property int index
                    readonly property bool on: (root.showcase ? "dark" : Settings.data.theme) === modelData[0]
                    x: (327 + 156 * index) * Theme.s; y: 282 * Theme.s; width: 124 * Theme.s; height: 170 * Theme.s
                    activeFocusOnTab: visible
                    Keys.onSpacePressed: Settings.set("theme", modelData[0])
                    Accessible.role: Accessible.RadioButton; Accessible.name: modelData[1]; Accessible.checked: on
                    Rectangle { visible: choice.on; width: parent.width; height: width; radius: 24 * Theme.s; color: "transparent"; border.width: 4 * Theme.s; border.color: Theme.accent }
                    Rectangle { x: 12 * Theme.s; y: x; width: 100 * Theme.s; height: width; radius: 12 * Theme.s; color: choice.index === 0 ? Theme.sampleLight : Theme.sampleDark }
                    Shape {                       // moitié claire de « System », coupée en biais
                        visible: choice.index === 2
                        x: 12 * Theme.s; y: x; width: 100 * Theme.s; height: width
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeWidth: -1; fillColor: Theme.sampleLight
                            startX: 16 * Theme.s; startY: 0
                            PathLine { x: 88 * Theme.s; y: 0 }
                            PathArc { x: 100 * Theme.s; y: 12 * Theme.s; radiusX: 12 * Theme.s; radiusY: 12 * Theme.s }
                            PathLine { x: 100 * Theme.s; y: 88 * Theme.s }
                            PathArc { x: 88 * Theme.s; y: 100 * Theme.s; radiusX: 12 * Theme.s; radiusY: 12 * Theme.s }
                            PathLine { x: 77 * Theme.s; y: 100 * Theme.s }
                            PathLine { x: 16 * Theme.s; y: 0 }
                        }
                    }
                    Line { cy: 150; anchors.horizontalCenter: parent.horizontalCenter; text: choice.modelData[1]; color: Theme.text }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("theme", choice.modelData[0]) }
                }
            }
            Repeater {
                id: dots
                // le bleu de Pylon ouvre la rangée et l'orange de VLC la ferme (choix de l'auteur)
                model: root.showcase ? Theme.accents.slice(0, 9) : [Theme.accents[9]].concat(Theme.accents.slice(1, 9), [Theme.accents[0]])
                Item {
                    id: dot
                    required property var modelData
                    required property int index
                    readonly property bool on: Qt.colorEqual(Theme.accent, modelData.value)
                    // de 73 à 713 : tous les 80 avec les 9 couleurs du design, un peu plus serrés avec celle de Pylon en plus
                    x: (73 + 640 / (dots.count - 1) * index) * Theme.s - width / 2; y: 655 * Theme.s
                    width: 64 * Theme.s; height: width
                    activeFocusOnTab: visible
                    Keys.onSpacePressed: Settings.set("accent", modelData.value)
                    Accessible.role: Accessible.RadioButton; Accessible.name: modelData.name; Accessible.checked: on
                    Rectangle { visible: dot.on; anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: 4 * Theme.s; border.color: Theme.mix(Qt.color(dot.modelData.value), Theme.libBg, 0.3) }
                    Rectangle { anchors.centerIn: parent; width: 40 * Theme.s; height: width; radius: width / 2; color: dot.on ? dot.modelData.value : Theme.mix(Qt.color(dot.modelData.value), Theme.libBg, 0.515) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Settings.set("accent", dot.modelData.value) }
                }
            }
        }

        // --- 3 : raccourcis ---
        Item {
            anchors.fill: parent
            visible: root.step === 2
            Line { cy: 81; anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Learn the basic keyboard shortcuts."); font.pixelSize: Theme.fontTrack; font.weight: Font.Normal }
            Repeater {
                // libellé, touches, signe entre les deux touches
                model: [[qsTr("Play / Pause"), ["Space"]], [qsTr("Toggle Fullscreen"), ["F"]],
                        [qsTr("Seek Backward / Forward"), ["←", "→"], "/"], [qsTr("Increase / Decrease Volume"), ["↑", "↓"], "/"],
                        [qsTr("Previous / Next Item"), ["<", ">"], "/"], [qsTr("Show / Hide Queue"), ["Q"]],
                        [qsTr("Previous / Next Frame"), [",", "."], "/"], [qsTr("Show / Hide File Browser"), ["L"]],
                        [qsTr("Cycle Subtitle Track"), ["V"]], [qsTr("Take a Snapshot"), ["SHIFT", "S"], "", true],
                        [qsTr("Cycle Audio Track"), ["B"]], [qsTr("Record"), ["SHIFT", "R"], "", true]]      // true : Pylon ne sait pas encore le faire
                Item {
                    id: act
                    required property var modelData
                    required property int index
                    visible: root.showcase || !modelData[3]
                    x: (index % 2 ? 605 : 62) * Theme.s; y: (154 + 82 * Math.floor(index / 2)) * Theme.s
                    Line { cy: 21.5; text: act.modelData[0] }
                    Row {
                        x: 240 * Theme.s
                        spacing: (act.modelData[2] ? 10 : 4) * Theme.s
                        Cap { pair: !!act.modelData[2]; text: Hotkeys.label(act.modelData[1][0]) }
                        Line { visible: !!act.modelData[2]; cy: 21.5; text: "/" }
                        Cap { pair: !!act.modelData[2]; visible: act.modelData[1].length > 1; text: act.modelData[1][1] || "" }
                    }
                }
            }
            Line { x: 62 * Theme.s; cy: 685.5; text: qsTr("Find the full list in the menu."); font.weight: Font.Normal; color: Theme.textDim }
        }

        PButton { visible: root.step > 0; x: 820 * Theme.s; y: 671 * Theme.s; text: qsTr("Back"); fill: Theme.windowBg; textSize: Theme.fontTitle; radius: Theme.radius; onClicked: root.step-- }
        PButton { x: 928 * Theme.s; y: 671 * Theme.s; kind: "solid"; textSize: Theme.fontTitle; radius: Theme.radius; text: root.step < 2 ? qsTr("Next") : qsTr("Finish"); onClicked: root.next() }
    }

    component Cap: Item {                         // touche de clavier : face de 42 avec bord de 3, tranche qui dépasse de 6
        property alias text: letter.text
        property bool pair: false                 // touches séparées par « / » : plus étroites
        width: "←→↑↓".indexOf(text) >= 0 ? 46 * Theme.s : Math.ceil(letter.implicitWidth + (pair ? 30 : 46) * Theme.s); height: 48 * Theme.s
        Rectangle { y: 10 * Theme.s; width: parent.width; height: 38 * Theme.s; radius: 12 * Theme.s; color: Theme.keySide }
        Rectangle { width: parent.width; height: 42 * Theme.s; radius: 12 * Theme.s; color: Theme.windowBg; border.width: 3 * Theme.s; border.color: Theme.keyEdge }
        Line { id: letter; cy: 21.5; anchors.horizontalCenter: parent.horizontalCenter; color: Theme.textActive }
    }
    FolderDialog { id: picker; currentFolder: StandardPaths.writableLocation(StandardPaths.MoviesLocation); onAccepted: folder.text = root.short(selectedFolder) }
}
