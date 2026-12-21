pragma Singleton
import QtQuick

// Icônes en chemins SVG, dans la boîte (largeur x hauteur) indiquée en commentaire.
QtObject {
    // logo Pylon, boîte 120 x 120, à tracer
    readonly property string pylon: "M60 8V22M45 22H75M30 42H90M56 22L36 110M64 22L84 110M45.5 80H74.5"

    // transport (pleins)
    readonly property string prev: "M0 0h1.3v8H0zM6 0v8L1.8 4z"            // 6 x 8
    readonly property string next: "M4.7 0H6v8H4.7zM0 0v8l4.2-4z"          // 6 x 8
    readonly property string play: "M0 0v9l8-4.5z"                          // 8 x 9
    readonly property string pause: "M1 0h2.2v9H1zM4.8 0H7v9H4.8z"          // 8 x 9

    // barre de titre
    readonly property string dots: "M0.2 1.5a1 1 0 1 0 2 0a1 1 0 1 0-2 0M3.5 1.5a1 1 0 1 0 2 0a1 1 0 1 0-2 0M6.8 1.5a1 1 0 1 0 2 0a1 1 0 1 0-2 0"  // 9 x 3 (plein)
    readonly property string sidebar: "M2 .5H8A1.5 1.5 0 0 1 9.5 2V7A1.5 1.5 0 0 1 8 8.5H2A1.5 1.5 0 0 1 .5 7V2A1.5 1.5 0 0 1 2 .5zM3.6 .5v8"  // 10 x 9
    readonly property string folder: "M.5 1.8A1 1 0 0 1 1.5.8h2.6l1 1.3h4.4a1 1 0 0 1 1 1V7.5a1 1 0 0 1-1 1h-8a1 1 0 0 1-1-1z"                 // 11 x 9
    readonly property string minimize: "M0 1h7"                                                                                           // 7 x 2
    readonly property string maximize: "M.5 .5h7v7h-7z"                                                                                   // 8 x 8
    readonly property string fullscreen: "M.5 3.2V.5h2.7M5.8 .5h2.7v2.7M8.5 5.8v2.7H5.8M3.2 8.5H.5V5.8"                                    // 9 x 9
    readonly property string close: "M.5 .5l7 7M7.5 .5l-7 7"                                                                              // 8 x 8

    // barre de contrôles
    readonly property string speaker: "M0.5 2.7V6.9L5.5 9.5V0.5Z M7.4 3.7V5.8 M9.2 3.1V6.4 M10.9 2V7.5"   // 12 x 10, contour + 3 barres (mesuré sur le design)
    readonly property string speakerWave: "M7.4 2.6a2.4 2.4 0 0 1 0 3.8"                                                                  // trait
    readonly property string audio: "M.5 4v1M2.8 2.5v4M5 .5v8M7.2 2v5M9.5 3.5v2"                                                          // 10 x 9
    readonly property string subtitles: "M2 .5H11A1.5 1.5 0 0 1 12.5 2V7A1.5 1.5 0 0 1 11 8.5H2A1.5 1.5 0 0 1 .5 7V2A1.5 1.5 0 0 1 2 .5zM3 4h2M6.5 4H10M3 6h3M7.5 6H10"  // 13 x 9
    readonly property string settings: "M5.5 3.6a1.9 1.9 0 1 0 .001 0zM5.5 .5v1.8M5.5 8.7v1.8M.5 5.5h1.8M8.7 5.5h1.8M2 2l1.3 1.3M7.7 7.7L9 9M9 2L7.7 3.3M3.3 7.7L2 9"  // 11 x 11
    readonly property string queue: "M0 .5h10M0 4h10M0 7.5h6.5"                                                                         // 10 x 8

    // bibliothèque (boîte 16 x 16, tracés)
    readonly property string home: "M2 7.5L8 2.5L14 7.5M3.5 6.5V13.5H12.5V6.5M6.5 13.5V9.5H9.5V13.5"
    readonly property string videos: "M2 3.5H14V12.5H2ZM6.5 6V10L10 8Z"
    readonly property string music: "M6 11.5V3.5L12.5 2.5V10.5M6 11.5a1.8 1.8 0 1 1-3.6 0a1.8 1.8 0 0 1 3.6 0M12.5 10.5a1.8 1.8 0 1 1-3.6 0a1.8 1.8 0 0 1 3.6 0"
    readonly property string network: "M7 8a1 1 0 1 0 2 0a1 1 0 1 0-2 0M4.8 5a4.5 4.5 0 0 0 0 6M11.2 5a4.5 4.5 0 0 1 0 6M2.8 3a7.5 7.5 0 0 0 0 10M13.2 3a7.5 7.5 0 0 1 0 10"
    readonly property string playlists: "M2 4H12M2 8H9M2 12H7M11 9.5V13.5L14 11.5Z"
    readonly property string recent: "M2.5 8a5.5 5.5 0 1 0 1.6-3.9M2.5 2.8V5.5H5.2M8 5V8.3L10 9.5"
    readonly property string add: "M8 3V13M3 8H13"
    readonly property string search: "M7 12a5 5 0 1 0 0-10a5 5 0 0 0 0 10ZM10.8 10.8L14 14"
    readonly property string grid: "M2 2H7V7H2ZM9 2H14V7H9ZM2 9H7V14H2ZM9 9H14V14H9Z"
    readonly property string list: "M2 3.5H3.5M5.5 3.5H14M2 8H3.5M5.5 8H14M2 12.5H3.5M5.5 12.5H14"
    readonly property string back: "M13 8H3M7.5 3.5L3 8L7.5 12.5"
    readonly property string forward: "M3 8H13M8.5 3.5L13 8L8.5 12.5"
    readonly property string folderBig: "M2 4.5A1 1 0 0 1 3 3.5H6.5L8 5H13A1 1 0 0 1 14 6V12A1 1 0 0 1 13 13H3A1 1 0 0 1 2 12Z"
    readonly property string playFill: "M5 3L13 8L5 13Z"
    // picture-in-picture, boîte 10 x 8
    readonly property string pip: "M1 0.5H9A0.5 0.5 0 0 1 9.5 1V7A0.5 0.5 0 0 1 9 7.5H1A0.5 0.5 0 0 1 0.5 7V1A0.5 0.5 0 0 1 1 0.5ZM5.5 4H8.5V6.5H5.5Z"
    // signet, boîte 8 x 10
    readonly property string bookmark: "M1 .5H7V9.2L4 6.8 1 9.2Z"
}
