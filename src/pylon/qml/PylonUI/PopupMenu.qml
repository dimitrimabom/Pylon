import QtQuick
import QtQuick.Controls.Basic

// Menu flottant au-dessus de la barre de contrôles : un titre, une liste à choix unique
// (la ligne courante est marquée) et, en bas, des éléments libres (réglages de délai, etc.).
Popup {
    id: root
    property string heading: ""
    property var items: []                 // [{id, name, current}]
    default property alias extra: extraCol.data
    signal picked(var id)

    popupType: Popup.Item
    z: 100    // dessiné dans la fenêtre (visible aussi dans les captures)
    padding: 8 * Theme.s
    closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape
    width: 230 * Theme.s    // largeur fixe : évite une boucle de calcul entre le menu et ses lignes

    background: Rectangle {
        color: Theme.popupBg
        border.color: Theme.popupBorder
        radius: 5 * Theme.s
    }

    contentItem: Column {
        spacing: 2 * Theme.s

        Text {
            text: root.heading
            color: Theme.textDim
            font.pixelSize: Theme.textPx(6.8)
            leftPadding: 4 * Theme.s
            bottomPadding: 3 * Theme.s
        }
        Repeater {
            model: root.items
            delegate: Rectangle {
                width: root.availableWidth
                height: 17 * Theme.s
                radius: 3 * Theme.s
                color: row.containsMouse ? Theme.popupHover : "transparent"
                Rectangle {
                    visible: modelData.current
                    x: 4 * Theme.s
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4 * Theme.s; height: 4 * Theme.s; radius: width / 2
                    color: Theme.accent
                }
                Text {
                    x: 14 * Theme.s
                    width: parent.width - 18 * Theme.s
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: modelData.name
                    color: modelData.current ? Theme.icoHover : Theme.text
                    font.pixelSize: Theme.textPx(7.6)
                }
                MouseArea {
                    id: row
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.picked(modelData.id); root.close() }
                }
            }
        }
        Column {
            id: extraCol
            width: root.availableWidth
            spacing: 2 * Theme.s
        }
    }
}
