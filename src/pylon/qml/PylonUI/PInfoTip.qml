import QtQuick
import QtQuick.Controls.Basic

// ⓘ à droite d'un libellé : l'aide s'affiche au survol. Le design ne montre que l'icône, pas la bulle.
SvgIcon {
    id: root
    property string text: ""
    name: "info"
    size: 17 * Theme.s
    color: area.containsMouse ? Theme.text : Theme.textFaint
    Tap { id: area; anchors.fill: parent; anchors.margins: -3 * Theme.s; role: Accessible.StaticText; label: root.text; cursorShape: Qt.ArrowCursor }
    ToolTip {
        id: tip
        visible: (area.containsMouse || (Focus.on && area.activeFocus)) && root.text !== ""
        delay: 250
        popupType: Popup.Item
        padding: 12 * Theme.s
        width: Math.min(line.advanceWidth + 2, 300 * Theme.s) + 2 * padding
        TextMetrics { id: line; font.family: "Inter"; font.pixelSize: Theme.fontBase; text: root.text }
        contentItem: PText { text: root.text; wrapMode: Text.WordWrap }
        background: Rectangle { color: Qt.alpha(Theme.menuBg, 1); radius: Theme.radius; Shadow {} }
    }
}
