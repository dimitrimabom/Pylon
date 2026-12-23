import QtQuick
import QtQuick.Dialogs
import Pylon

// Réglages : pages à gauche, lignes à droite (contenu dans Prefs). La recherche parcourt toutes les pages.
PDialog {
    id: root
    property string page: "general"
    property bool showcase: false          // comparaison avec le design : toutes ses lignes, avec ses valeurs
    property bool more: false              // « Advanced Options » ouvert
    property alias query: search.text
    property alias scroll: flick.contentY
    readonly property var found: Prefs.search(query)
    readonly property bool searching: query.trim() !== ""
    readonly property var current: showcase ? { title: Prefs.pages[page].title, body: Prefs.keep(Prefs.pages[page].body, true), more: Prefs.keep(Prefs.pages[page].more, true) } : Prefs.real[page] || Prefs.real.general
    readonly property var nav: showcase ? Prefs.nav : Prefs.navShown
    function go(p) { query = ""; page = p; search.leave() }
    onPageChanged: { more = false; flick.contentY = 0 }
    onSearchingChanged: flick.contentY = 0
    onAboutToShow: query = ""

    height: 865 * Theme.s
    title: searching ? qsTr("Search Results") : current.title; titleX: 240 * Theme.s; titleSize: Theme.fontTitle; titleColor: Theme.heading; closeMargin: 18 * Theme.s
    buttons: false; fill: Theme.panelBg

    PTextField {
        id: search
        x: 8 * Theme.s; y: 8 * Theme.s; width: 200 * Theme.s; height: 34 * Theme.s
        bordered: false; fill: Theme.field; icon: "search"; inset: 42 * Theme.s; placeholder: qsTr("Search")
        holdEscape: text !== ""
        onEscaped: text = ""
    }
    Rectangle { y: 50 * Theme.s; width: 216 * Theme.s; height: 815 * Theme.s; bottomLeftRadius: 12 * Theme.s; color: Theme.panelFootBg }
    Rectangle {
        x: 8 * Theme.s; y: 58 * Theme.s; width: 200 * Theme.s; height: 799 * Theme.s; radius: Theme.radius; color: Theme.sheet
        Column {
            readonly property bool roams: true
            y: 1 * Theme.s
            Repeater {
                model: root.nav
                delegate: Item {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool head: modelData[0] === ""
                    readonly property bool on: !head && modelData[0] === root.page && !root.searching
                    width: 200 * Theme.s; height: (head ? (index ? 41 : 42) : 48) * Theme.s
                    Rectangle { visible: tab.on || !tab.head && hover.containsMouse; x: 6 * Theme.s; y: 4 * Theme.s; width: 188 * Theme.s; height: 40 * Theme.s; radius: Theme.radiusInner; color: Theme.navActive; opacity: tab.on ? 1 : 0.5 }
                    SvgIcon { visible: !tab.head; x: 14 * Theme.s; y: 12 * Theme.s; name: tab.head ? "" : tab.modelData[2] + (tab.on ? "_active" : "") }
                    PText { x: (tab.head ? 16 : 50) * Theme.s; y: Math.round((tab.head ? (tab.index ? 20 : 22) : 24) * Theme.s - height / 2); text: tab.modelData[1]; color: tab.head ? Theme.textDim : tab.on ? Theme.textActive : Theme.text }
                    Tap { id: hover; anchors.fill: parent; enabled: !tab.head; role: Accessible.PageTab; label: tab.modelData[1]; on: tab.on; cursorShape: tab.head ? Qt.ArrowCursor : Qt.PointingHandCursor; onTapped: root.go(tab.modelData[0]) }
                }
            }
        }
    }

    component Sections: Column {
        id: secs
        property var sections: []
        Repeater {
            model: secs.sections
            delegate: Column {
                id: sec
                required property var modelData
                required property int index
                Item {
                    visible: sec.modelData.title !== ""
                    width: 784 * Theme.s; height: ((sec.index === 0 ? 64 : 69) + (sec.modelData.pre || 0)) * Theme.s
                    PText { y: Math.round((sec.index === 0 ? 39 : 44) * Theme.s - height / 2); text: sec.modelData.title; font.pixelSize: Theme.fontTitle; font.weight: Font.Medium; color: Theme.title }
                }
                Item { visible: sec.modelData.title === ""; width: 1; height: 25 * Theme.s }
                Repeater {
                    model: sec.modelData.rows
                    delegate: SettingRow { required property var modelData; required property int index; row: modelData; first: index === 0; showcase: root.showcase; onBrowse: (r) => { picker.row = r; picker.open() } }
                }
            }
        }
    }
    Flickable {
        id: flick
        x: 240 * Theme.s; y: 50 * Theme.s; width: 800 * Theme.s; height: 815 * Theme.s
        contentHeight: content.height + 24 * Theme.s
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: content
            Sections { visible: !root.searching; sections: root.searching ? [] : root.current.body }
            Item {
                visible: !root.searching && root.current.more.length > 0
                width: 784 * Theme.s; height: 63 * Theme.s
                PButton { y: 25 * Theme.s; width: parent.width; height: 38 * Theme.s; kind: "wide"; text: qsTr("Advanced Options"); trailingIcon: root.more ? "chevron_down" : "chevron_right"; onClicked: root.more = !root.more }
            }
            Sections { visible: root.more && !root.searching; sections: visible ? root.current.more : [] }
            Sections { visible: root.searching; sections: root.found }
            PText { visible: root.searching && root.found.length === 0; topPadding: 28 * Theme.s; text: qsTr("No setting matches “%1”").arg(root.query.trim()); color: Theme.textDim }
        }
    }
    // repère de défilement : le design n'en montre pas, il n'apparaît que pendant le mouvement
    Rectangle {
        x: 1040 * Theme.s; width: 4 * Theme.s; radius: width / 2; color: Theme.knobOff
        y: flick.y + flick.visibleArea.yPosition * flick.height; height: flick.visibleArea.heightRatio * flick.height
        opacity: flick.moving && height < flick.height ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }
    FileDialog {
        id: picker
        property var row: ({})
        title: row.text || ""
        fileMode: row.save ? FileDialog.SaveFile : FileDialog.OpenFile
        onAccepted: Fx.restart(row.key, Library.localPath(selectedFile.toString()))
    }
}
