import QtQuick
import Pylon

Column {
    id: root
    property bool showcase: false
    property bool expand: false
    component Drop: PanelRow { id: d; property var options: []; property var value; signal picked(var v); h: 68; cy: 34
        PDropdown { inset: 18; width: 220 * Theme.s; height: 48 * Theme.s; options: d.options; value: d.value; onPicked: (v) => d.picked(v) } }
    component ToggleAt: PToggle { property string key: ""; x: 276 * Theme.s; checked: !root.showcase && Fx.get(key, false) === true; onToggled: (v) => Fx.set(key, v, false) }
    component Cap: PText { property real cy: 0; x: 16 * Theme.s; y: Math.round((cy - 1) * Theme.s - height / 2); color: Theme.textDim }
    component Cut: Rectangle { x: 2 * Theme.s; width: 356 * Theme.s; height: Theme.s; color: Theme.sheetRule }
    component ColorField: ValueField { property string key: ""; x: 152 * Theme.s; width: 116 * Theme.s; height: 32 * Theme.s; bordered: false; inset: 12 * Theme.s; textColor: Theme.textDim
        value: Fx.get(key, "#FF0000"); swatch: value
        onEdited: (t) => { if (/^#?[0-9a-fA-F]{6}$/.test(t.trim())) Fx.set(key, "#" + t.trim().replace("#", "").toUpperCase(), "#FF0000") } }

    PanelHead { text: qsTr("Defaults") }
    PanelRow { h: 46; cy: 23; label: qsTr("Flip") }
    Item { width: 400 * Theme.s; height: 62 * Theme.s
        PSegmented { x: 20 * Theme.s; y: 5 * Theme.s; width: 360 * Theme.s; height: 44 * Theme.s; value: root.showcase ? 0 : Settings.data.flip
                     options: [[0, qsTr("None")], [1, qsTr("Horizontal")], [2, qsTr("Vertical")]]; onPicked: (v) => Settings.set("flip", v) } }
    PanelRow { h: 66; cy: 32; label: qsTr("Rotate")
        ValueField { value: (root.showcase ? 0 : Settings.data.turn) + " deg"
                     onEdited: (t) => { var v = parseFloat(t.replace(",", ".")); if (!isNaN(v)) Settings.set("turn", ((Math.round(v * 10) / 10) % 360 + 360) % 360) } } }
    Drop { label: qsTr("Zoom"); options: [[0.25, qsTr("1:4 Quarter")], [0.5, qsTr("1:2 Half")], [1, qsTr("1:1 Original")], [2, qsTr("2:1 Double")]]; value: root.showcase ? 1 : Settings.data.zoom; onPicked: (v) => Settings.set("zoom", v) }
    // HDR, définition et rendu à distance : pas possibles avec libVLC 3 dans Pylon, montrés seulement sur la planche de comparaison
    Drop { visible: root.showcase; label: "HDR"; options: [[0, "Auto"]]; value: 0 }
    Drop { visible: root.showcase; label: "Resolution"; options: [[0, "Best Available"]]; value: 0 }
    Drop { label: qsTr("Aspect Ratio"); options: [["", qsTr("Default")], ["16:9", "16:9"], ["4:3", "4:3"], ["1:1", "1:1"], ["21:9", "21:9"]]; value: root.showcase ? "" : Settings.data.aspect; onPicked: (v) => Settings.set("aspect", v) }
    Drop { label: qsTr("Crop"); options: [["", qsTr("Default")], ["16:9", "16:9"], ["4:3", "4:3"], ["1:1", "1:1"], ["2.35:1", "2.35:1"]]; value: root.showcase ? "" : Settings.data.crop; onPicked: (v) => Settings.set("crop", v) }
    Drop { visible: root.showcase; label: "Render"; options: [[0, "Local"]]; value: 0 }
    Item { width: 1; height: 10 * Theme.s }
    PanelRule {}
    PanelHead { text: qsTr("Filters") }
    PanelRow { h: 44; cy: 16; label: qsTr("Essential") }
    FxSection { rows: Fx.essential; showcase: root.showcase; open: root.expand }
    PanelRow { h: 62; cy: 34; label: qsTr("Colors") }
    FxSection {
        open: root.expand
        bodyHeight: 755
        Cap { cy: 70.5; text: qsTr("Color Extraction") }
        ColorField { key: "extColor"; y: 54 * Theme.s }
        ToggleAt { key: "extOn"; y: 54 * Theme.s }
        Cut { y: 106 * Theme.s }
        Cap { cy: 142.5; text: qsTr("Color Threshold") }
        ColorField { key: "thrColor"; y: 126 * Theme.s }
        ToggleAt { id: thr; key: "thrOn"; y: 126 * Theme.s }
        FxSlider { y: 165 * Theme.s; def: Fx.threshold[0]; gray: !thr.checked; showcase: root.showcase }
        FxSlider { y: 241 * Theme.s; def: Fx.threshold[1]; gray: !thr.checked; showcase: root.showcase }
        Cut { y: 326 * Theme.s }
        Cap { cy: 362.5; text: qsTr("Negate Colors") }
        ToggleAt { key: "negOn"; y: 346 * Theme.s }
        Cut { y: 388 * Theme.s }
        Cap { cy: 414.5; text: qsTr("Posterize") }
        ToggleAt { key: "posOn"; y: 398 * Theme.s }
        Cut { y: 440 * Theme.s }
        Cap { cy: 471.5; text: qsTr("Gradient") }
        ToggleAt { id: gra; key: "graOn"; y: 455 * Theme.s }
        PDropdown { inset: 18; textColor: gra.checked ? Theme.text : Theme.textDim; x: 16 * Theme.s; y: 502 * Theme.s; width: 328 * Theme.s; height: 48 * Theme.s; options: [["gradient", qsTr("Gradient")], ["edge", qsTr("Edge")], ["hough", qsTr("Hough")]]
                    value: Fx.get("graMode", "gradient"); onPicked: (v) => Fx.set("graMode", v, "gradient") }
        Cap { cy: 581.5; text: qsTr("Color") }
        ToggleAt { key: "graColor"; y: 565 * Theme.s }
        Cap { cy: 628.5; text: qsTr("Cartoon") }
        ToggleAt { key: "graCartoon"; y: 612 * Theme.s }
        Cut { y: 659 * Theme.s }
        FxSlider { y: 670 * Theme.s; def: Fx.sepia[0]; showcase: root.showcase }
    }
    PanelRow { h: 62; cy: 34; label: qsTr("Crop") }
    FxSection {
        open: root.expand
        bodyHeight: 152
        id: cropBox
        property bool linkV: false
        property bool linkH: false
        function put(i, v) {
            var e = (Settings.data.edges || [0, 0, 0, 0]).slice(); e[i] = v
            if (i < 2 && linkV) e[1 - i] = v
            if (i > 1 && linkH) e[5 - i] = v
            Settings.set("edges", e)
        }
        component Edge: Rectangle {
            id: edge
            property int side: 0
            property string label: ""
            property real numX: 0
            readonly property int value: root.showcase ? 0 : (Settings.data.edges || [0, 0, 0, 0])[side]
            width: 141 * Theme.s; height: 33 * Theme.s; radius: Theme.radiusInner; color: Theme.track
            PText { x: 12 * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: edge.label; color: Theme.textDim }
            ValueField { id: num; x: edge.numX * Theme.s; width: 46 * Theme.s; height: parent.height; bordered: false; fill: "transparent"; inset: 0; textColor: Theme.text; value: String(edge.value)
                         onEdited: (t) => { var v = parseInt(t); if (!isNaN(v)) cropBox.put(edge.side, Math.max(0, v)) } }
            PText { x: (edge.numX + 4 + 9 * num.text.length) * Theme.s; anchors.verticalCenter: parent.verticalCenter; text: "px"; color: Theme.textFaint }
        }
        Edge { side: 0; x: 16 * Theme.s; y: 54 * Theme.s; label: qsTr("Top"); numX: 72 }
        Edge { side: 1; x: 165 * Theme.s; y: 54 * Theme.s; label: qsTr("Bottom"); numX: 72 }
        Edge { side: 2; x: 16 * Theme.s; y: 103 * Theme.s; label: qsTr("Left"); numX: 72 }
        Edge { side: 3; x: 165 * Theme.s; y: 103 * Theme.s; label: qsTr("Right"); numX: 72 }
        BarButton { cx: 329; cy: 70.5; name: "link"; label: qsTr("Link top and bottom"); active: cropBox.linkV; onClicked: cropBox.linkV = !cropBox.linkV }
        BarButton { cx: 329; cy: 119.5; name: "link"; label: qsTr("Link left and right"); active: cropBox.linkH; onClicked: cropBox.linkH = !cropBox.linkH }
    }
    Item { width: 1; height: 20 * Theme.s }
}
