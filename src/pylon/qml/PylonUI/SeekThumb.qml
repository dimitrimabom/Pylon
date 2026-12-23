import QtQuick

// Vignette au survol de la barre de lecture : image de 256 x 144 (si elle existe) et heure en dessous.
Rectangle {
    id: root
    property string source: ""
    property string time: ""
    property string caption: ""        // réplique sous la souris, sur la frise des sous-titres

    width: 272 * Theme.s
    height: col.height + 16 * Theme.s
    radius: 8 * Theme.s
    color: Theme.control
    Shadow { radius: parent.radius }
    Column {
        id: col
        x: 8 * Theme.s; y: 8 * Theme.s
        width: 256 * Theme.s
        spacing: 8 * Theme.s
        Image {
            visible: root.source !== ""
            width: 256 * Theme.s; height: 144 * Theme.s
            source: root.source
            asynchronous: true
            retainWhileLoading: true
            fillMode: Image.PreserveAspectFit
        }
        PText { visible: root.caption !== ""; width: parent.width; text: root.caption; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter }
        PText { width: parent.width; text: root.time; color: Theme.textActive; horizontalAlignment: Text.AlignHCenter }
    }
}
