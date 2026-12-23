import QtQuick

// Trait entre deux sections : ne prend pas de place dans la colonne.
Item {
    width: 400 * Theme.s
    height: 0.001          // 0 : la colonne ne la placerait pas
    Rectangle { y: -0.5 * Theme.s; width: parent.width; height: Theme.s; color: Theme.separator }
}
