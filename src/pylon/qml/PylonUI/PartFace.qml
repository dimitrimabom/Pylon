import QtQuick

// Un élément de barre tel que la boîte le montre : son icône dans un cadre en pointillés.
Item {
    id: root
    property BarInfo info
    property string ident: "spacer"
    property bool hot: false
    property bool backed: false               // fond plein, pour rester lisible au-dessus de la vidéo
    Rectangle { visible: root.backed; anchors.fill: parent; color: Theme.windowBg }
    Dashes { anchors.fill: parent }
    SvgIcon { anchors.centerIn: parent; name: root.info ? root.info.defs[root.ident][0] : ""; color: root.hot ? Theme.icoHover : Theme.ico }
    Rectangle { visible: root.ident === "divider"; anchors.centerIn: parent; width: 2 * Theme.s; height: 18 * Theme.s; color: Theme.barDivider }
    Rectangle { visible: root.ident === "seek"; anchors.centerIn: parent; width: 22 * Theme.s; height: 8 * Theme.s; radius: 2 * Theme.s; color: Theme.track
                Rectangle { width: 11 * Theme.s; height: parent.height; radius: parent.radius; color: Theme.accent } }
    Rectangle { visible: root.ident === "thumbnail"; anchors.centerIn: parent; width: 24 * Theme.s; height: width; color: Theme.barDivider }
}
