import QtQuick

// Icône cliquable. La zone cliquable dépasse un peu de l'icône (comme un vrai bouton).
Item {
    id: root
    property real vw: 10
    property real vh: 10
    property string strokePath: ""
    property string fillPath: ""
    property string strokePath2: ""
    property real strokeWidth: 1
    property bool active: false
    signal clicked

    implicitWidth: vw * Theme.s
    implicitHeight: vh * Theme.s

    Icon {
        anchors.centerIn: parent
        vw: root.vw
        vh: root.vh
        strokePath: root.strokePath
        strokePath2: root.strokePath2
        fillPath: root.fillPath
        strokeWidth: root.strokeWidth
        color: root.active ? Theme.accent : (area.containsMouse ? Theme.icoHover : Theme.ico)
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -6 * Theme.s
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
