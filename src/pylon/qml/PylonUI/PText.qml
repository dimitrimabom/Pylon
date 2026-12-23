import QtQuick

// Texte du design : Inter 14, sans retouche des lettres.
Text {
    color: Theme.text
    font.family: "Inter"
    font.pixelSize: Theme.fontBase
    font.hintingPreference: Font.PreferNoHinting
    renderType: Text.CurveRendering     // lissage gris, sans franges de couleur
    topPadding: Theme.s                 // les lettres du design sont posées 1 px plus bas que le centre
    verticalAlignment: Text.AlignVCenter
}
