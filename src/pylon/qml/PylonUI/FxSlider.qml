import QtQuick

// Un curseur d'effet : libellé, valeur à droite si elle a un texte, piste de 328. def : voir Fx.
Item {
    id: root
    property var def: []
    property bool showcase: false
    property bool gray: false
    readonly property real value: showcase ? def[8] : Number(Fx.get(def[0], def[4]))
    x: 16 * Theme.s
    width: 328 * Theme.s; height: 65 * Theme.s
    PText { y: Math.round(18 * Theme.s - height / 2); text: root.def[1]; color: Theme.textDim }
    PText { visible: !!root.def[7]; anchors.right: parent.right; y: Math.round(18 * Theme.s - height / 2); text: root.def[7] ? root.def[7](root.showcase ? root.def[4] : root.value) : ""; color: Theme.textDim }
    PSlider {
        y: 41 * Theme.s
        width: parent.width
        gray: root.gray
        naming: root.def[1] || ""
        from: root.def[2]; to: root.def[3]; value: root.value; defaultValue: root.def[4]; stepSize: root.def[5]; ticks: root.def[6]
        onMoved: (v) => Fx.set(root.def[0], v, root.def[4])
    }
}
