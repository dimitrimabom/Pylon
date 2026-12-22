<p align="center"><img src="brand/banner.svg" alt="Pylon — a modern, community-driven media player with a VLC-style interface"></p>

# Pylon

<p align="center"><img src="docs/screenshots/demo.gif" width="720" alt="A quick tour of Pylon: library, player, subtitles panel, light theme, settings"></p>

**A modern, community-driven media player with a VLC-style interface.**
Built with Qt/QML (PySide6) on top of the [libVLC](https://www.videolan.org/vlc/libvlc.html) playback engine.

> Pylon is an independent project. It is **not** made by, affiliated with, or endorsed by VideoLAN. It uses the libVLC engine ("Powered by libVLC") but is not a fork of the VLC application.

> 🇫🇷 *Pylon est un lecteur multimédia communautaire à l'interface inspirée de VLC, construit avec Qt/QML sur le moteur libVLC. Les contributions sont les bienvenues, même pour de petites choses.*

## Where this comes from

Pylon is an attempt to turn a community design into a real, working player.

- **Design:** [VLC Redesign (Community)](https://www.figma.com/design/brj874B5fHJXFv7zJ57enB/VLC-Redesign--Community-?node-id=0-1&p=f&t=UBmIIWOwJHbvGyaN-0) on Figma, by **juxtopposed**.
  Full credit for the layout, flows and visual language goes to them. The design images are *not* included in this repository.
- **The designer's own video about this design:** https://www.youtube.com/watch?v=ERFeOgqk324
- **The designer's YouTube channel:** https://www.youtube.com/@juxtopposed

The default accent is sky blue (the original design uses orange), and the logo is an electric pylon.
If you are the design's author and would like something changed or removed, please open an issue.

## Try it (early alpha, Windows)

**[Download Pylon-Setup-0.1.0.exe](https://github.com/dimitrimabom/Pylon/releases/tag/v0.1.0-alpha)** from the Releases page (pre-release, 64-bit Windows, no VLC installation needed).

- This is an **early alpha**: you can see what already works and what is still missing. Expect rough edges.
- The installer is **not code-signed yet**, so Windows SmartScreen may warn you ("More info" → "Run anyway"). You can check the SHA-256 shown in the release notes.
- It installs for the current user and does not need administrator rights. Your files are never modified.

### Tell us what you think
- 🐞 Found a bug? [Open a bug report](https://github.com/dimitrimabom/Pylon/issues/new/choose)
- 💡 Missing something? [Suggest an idea](https://github.com/dimitrimabom/Pylon/issues/new/choose)
- 🆘 Stuck? [Ask for support](https://github.com/dimitrimabom/Pylon/issues/new/choose) (choose "I need support using Pylon")
- 💬 Just chatting or asking a question: [Discussions](https://github.com/dimitrimabom/Pylon/discussions)

## Screenshots

These are screenshots of Pylon itself (not of the Figma file).

| Player with the subtitles panel | Library home |
|---|---|
| ![Player](docs/screenshots/player.png) | ![Library](docs/screenshots/library.png) |
| Settings | Customize the control bar |
| ![Settings](docs/screenshots/settings.png) | ![Customize](docs/screenshots/customize.png) |

## Current state (early, Windows first)

Working today:
- Playback of video/audio through libVLC, subtitles (with delay, presets, appearance), audio and speed menus, volume up to 200 %, queue, bookmarks
- Library (home, videos, music, playlists, recent), mini-player, floating settings dialog, onboarding
- Fullscreen with auto-hiding bars and side panel
- Light and dark themes, customizable control bar, profiles

Not done yet (see **Help wanted**): many settings pages, music mode, some dialogs, macOS and Linux builds.

## Run it (development)

Requirements: Python 3.11+, and [VLC](https://www.videolan.org/vlc/) installed (Pylon loads its libVLC).

```powershell
python -m venv .venv
.venv\Scripts\pip install PySide6-Essentials python-vlc
.venv\Scripts\python src\pylon\main.py
```

A Windows installer recipe (PyInstaller + Inno Setup) is in `packaging/`.

## Help wanted 🙌

This is a community project and it needs more hands. You do not need to be an expert, pick anything:

- **Design fidelity:** compare the app with the Figma and fix differences (spacing, colours, states)
- **Settings pages:** add real, working settings (each row must do something)
- **Music mode:** big cover, waveform bar, ±15 s buttons
- **Dialogs:** keyboard shortcuts editor, network stream, subtitle search
- **macOS and Linux:** builds, packaging, testing (GitHub Actions)
- **Translations**, accessibility, keyboard navigation
- **Bug reports:** try it on your own files and tell us what breaks

Open an issue to say what you want to take, or just send a pull request. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Pylon's own code is released under the **GNU LGPL v3** (see [LICENSE](LICENSE)).
Third-party components: libVLC (LGPL 2.1+), Qt 6 / PySide6 (LGPL 3), python-vlc (LGPL 2.1+). Details in [packaging/LICENSES.txt](packaging/LICENSES.txt).
"VLC" and the VLC cone are trademarks of VideoLAN and are not used by this project.
