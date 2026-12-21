# Pylon – plan de développement

Lecteur multimédia propulsé par libVLC. Interface Qt/QML (PySide6). Cible : Windows d'abord, puis macOS, Linux en option.
Les durées sont des estimations grossières, en « sessions de travail » avec Claude (1 session ≈ quelques heures).

## Phase 0 – Fondations (FAIT)
- Nom, logo (pylône, version C), charte graphique, couleur d'accent par défaut `#38BDF8`.
- Maquette HTML du lecteur, cotes relevées sur le design Figma.
- À faire encore : demander à l'auteur du Figma l'autorisation d'utiliser son design, et le créditer.

## Phase 1 – Mise en place (1 session)
- Installer Python 3.12, PySide6 (~0,5 Go), python-vlc, libVLC (VLC portable ou DLL).
- Dépôt git, structure `src/pylon/` (qml/, core/, assets/), dossier `third_party/`.
- **Test de faisabilité (le plus risqué, à faire en premier) :** afficher une vidéo libVLC dans une fenêtre QML avec un contrôle superposé. Si ça ne marche pas, plan B : Qt Multimedia.

## Phase 2 – Squelette de l'interface (2 sessions)
- Fenêtre sans cadre : barre de titre personnalisée, boutons de fenêtre, déplacement, redimensionnement.
- Thème : couleurs, accent changeable (7 couleurs), clair/sombre/système.
- Composants repris du design : bouton lecture, barre de progression (piste sombre, partie jouée teintée, poignée), volume en coin vert, icônes.
- Écran lecteur statique, identique à la maquette.

## Phase 3 – Lecteur fonctionnel (2 à 3 sessions)
- Ouvrir un fichier (dialogue + glisser-déposer), lecture, pause, position, volume, muet.
- Temps écoulé/total, plein écran, raccourcis clavier (Espace, flèches, F, etc.).
- Contrôles qui se masquent en plein écran.
- Jalon 1 : un lecteur Windows utilisable au quotidien.

## Phase 4 – Audio, sous-titres, lecture (1 à 2 sessions)
- Choix de piste audio et de sous-titres, décalage des sous-titres, vitesse, rapport d'image.
- Style des sous-titres (taille, couleur) branché sur libVLC.
- Image suivante/précédente, capture d'image, enregistrement.

## Phase 5 – Bibliothèque (3 à 4 sessions)
- Barre latérale (Accueil, Vidéos, Musique, Réseau, Playlists, Récent, Ajouter).
- Analyse d'un dossier, base SQLite, miniatures, grille, tri, recherche, fil d'Ariane.
- File d'attente, playlists, « Récent », mini-lecteur flottant.
- « Réseau » (flux, UPnP) : reporté après la première version.
- Jalon 2 : bibliothèque complète.

## Phase 6 – Onboarding et réglages (2 sessions)
- Les 3 écrans d'accueil : dossier média, thème et couleur, raccourcis.
- Écran de réglages (lecture, audio, sous-titres, vidéo, apparence, raccourcis) branché sur libVLC.
- Option « options avancées libVLC » pour les curieux.

## Phase 7 – Sous-titres interactifs (2 à 3 sessions)
- Lecture des fichiers `.srt` / `.ass`, synchronisation avec la position de la vidéo, affichage par-dessus.
- Pour les sous-titres intégrés : extraction avec ffmpeg.
- Interaction : clic sur un mot, traduction/définition (le service reste à choisir).
- Jalon 3 : version bêta complète.

## Phase 8 – Qualité (2 sessions)
- Tests automatiques sur la logique (bibliothèque, réglages), tests manuels sur plusieurs formats.
- Performances (gros dossiers, 4K), accessibilité (clavier, contrastes), français et anglais.

## Phase 9 – Version Windows (2 sessions)
- Empaquetage (`pyside6-deploy` ou PyInstaller) avec libVLC embarqué, installateur.
- Page « À propos » : licences LGPL (Qt, libVLC), crédits, « propulsé par libVLC ».
- Signature de code (optionnelle, payante) pour éviter l'avertissement SmartScreen.
- Jalon 4 : première version publique Windows.

## Phase 10 – macOS (3 sessions, tests sur un vrai Mac nécessaires)
- Build automatique via GitHub Actions (runner macOS).
- Adapter : boutons de fenêtre à gauche, raccourcis Cmd, barre de menus.
- Signature et notarisation Apple (compte développeur environ 99 $ par an).
- Jalon 5 : version macOS.

## Phase 11 – Linux (option, 1 à 2 sessions)
- AppImage ou Flatpak.

## Phase 12 – Publication
- Dépôt GitHub public (le code doit être publié si on distribue, licence compatible LGPL/GPL).
- Page web, journal des changements, système de mises à jour.
- Rappel : ne jamais utiliser « VLC » ou le cône dans le nom ou le logo.

## Décisions et prérequis
| Quand | Quoi |
|---|---|
| Phase 0 | Autorisation de l'auteur du Figma |
| Phase 1 | Compte GitHub |
| Phase 7 | Service de traduction pour les sous-titres interactifs |
| Phase 9 | Certificat de signature Windows (optionnel) |
| Phase 10 | Accès à un Mac pour tester, et compte développeur Apple |

## Principales incertitudes
- Rendu vidéo libVLC dans QML (phase 1) : conditionne toute la suite.
- Sous-titres interactifs : libVLC ne fournit pas le texte, il faut le lire nous-mêmes.
- macOS : impossible à valider sans Mac.
