import QtQuick

// Champ de saisie. bordered : bord de 2 px ; icon : loupe à gauche ; swatch : carré de couleur à droite ; multiline : zone de texte.
Rectangle {
    id: root
    property alias text: input.text
    property string placeholder: ""
    property string icon: ""
    property color iconColor: Theme.textDim
    property string swatch: ""
    property bool bordered: true
    property bool holdPlain: false      // le texte d'attente dit la valeur en vigueur : même couleur qu'une valeur
    property real swatchEnd: 7 * Theme.s
    property bool multiline: false
    property bool secret: false            // mot de passe : des points à la place des lettres
    property color textColor: Theme.text
    property real textSize: Theme.fontBase
    property color fill: Theme.track
    property real inset: icon !== "" ? 41 * Theme.s : 14 * Theme.s
    property real endPad: 12 * Theme.s
    property string naming: ""
    property string help: ""
    // un mot de passe ne donne pas son nom lui-même aux lecteurs d'écran : son cadre le fait
    Accessible.role: secret ? Accessible.Grouping : Accessible.NoRole
    Accessible.name: secret ? naming : ""
    signal accepted
    signal escaped
    property bool holdEscape: false        // Échap rend la valeur d'avant au lieu de fermer le panneau
    readonly property bool editing: input.activeFocus
    function leave() { input.focus = false }
    function focusInput() { input.forceActiveFocus() }

    implicitWidth: 140 * Theme.s
    implicitHeight: 36 * Theme.s
    radius: Theme.radius
    color: bordered ? Theme.fieldBorder : fill
    Rectangle {
        visible: root.bordered
        anchors.fill: parent; anchors.margins: Theme.border
        radius: Theme.radiusInner
        color: root.fill
    }
    SvgIcon { visible: root.icon !== ""; name: root.icon; color: root.iconColor; x: 8 * Theme.s; anchors.verticalCenter: parent.verticalCenter }
    Flickable {
        id: flick
        x: root.inset
        y: root.multiline ? 10 * Theme.s : 0
        width: root.width - x - (root.swatch !== "" ? 36 * Theme.s : root.endPad)
        height: root.height - 2 * y
        contentWidth: root.multiline ? width : Math.max(width, input.contentWidth + 2)
        contentHeight: root.multiline ? Math.max(height, input.contentHeight) : height
        clip: true
        interactive: root.multiline
        function follow(r) {
            if (contentX > r.x) contentX = r.x
            else if (contentX + width < r.x + r.width) contentX = r.x + r.width - width
            if (contentY > r.y) contentY = r.y
            else if (contentY + height < r.y + r.height) contentY = r.y + r.height - height
        }
        TextEdit {
            id: input
            width: flick.contentWidth
            height: flick.contentHeight
            verticalAlignment: root.multiline ? TextEdit.AlignTop : TextEdit.AlignVCenter
            wrapMode: root.multiline ? TextEdit.WrapAnywhere : TextEdit.NoWrap
            color: root.secret ? "transparent" : root.textColor
            selectionColor: Theme.accentDim
            selectedTextColor: Theme.accentOnDim
            selectByMouse: true
            activeFocusOnTab: true
            font.family: "Inter"
            font.pixelSize: root.textSize
            font.hintingPreference: Font.PreferNoHinting
            renderType: TextEdit.CurveRendering
            topPadding: Theme.s
            Keys.onTabPressed: Focus.next(input, true)          // sinon le champ écrirait une tabulation
            Keys.onBacktabPressed: Focus.next(input, false)
            Accessible.role: Accessible.EditableText
            Accessible.name: root.naming || root.placeholder
            Accessible.description: root.help
            Accessible.focusable: true
            Accessible.passwordEdit: root.secret
            Accessible.multiLine: root.multiline
            readonly property Item frame: root
            onCursorRectangleChanged: flick.follow(cursorRectangle)
            // une seule ligne : Entrée valide, et un collage sur plusieurs lignes est remis sur une
            onTextChanged: if (!root.multiline && /[\r\n]/.test(text)) text = text.replace(/[\r\n]+/g, " ")
            Keys.onReturnPressed: (e) => { if (root.multiline) e.accepted = false; else root.accepted() }
            Keys.onEnterPressed: (e) => { if (root.multiline) e.accepted = false; else root.accepted() }
            Keys.onShortcutOverride: (e) => { if (e.key === Qt.Key_Escape) e.accepted = root.holdEscape }
            Keys.onEscapePressed: (e) => { e.accepted = root.holdEscape; root.escaped() }
        }
        PText { visible: root.secret; height: flick.height; text: "•".repeat(input.text.length); color: root.textColor }
        PText {
            visible: input.text === ""
            height: root.multiline ? implicitHeight : flick.height
            text: root.placeholder
            color: root.holdPlain ? root.textColor : Theme.textFaint
        }
    }
    Rectangle {
        visible: root.swatch !== ""
        anchors.right: parent.right; anchors.rightMargin: root.swatchEnd
        anchors.verticalCenter: parent.verticalCenter
        width: 22 * Theme.s; height: width
        color: root.swatch !== "" ? root.swatch : "transparent"
        border.width: Math.max(1, Theme.s)
        border.color: Theme.mix(Theme.swatchEdge, color, 0.21)
    }
    MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onClicked: input.forceActiveFocus() }
}
