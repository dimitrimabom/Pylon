<p align="center"><img src="brand/banner.png" alt="RLC, a modern, open source media player"></p>

# RLC

**A modern, open source media player for Windows.**
Built with Rust and [Slint](https://slint.dev/) on top of the [libVLC](https://www.videolan.org/vlc/libvlc.html) playback engine.

> 🇫🇷 *RLC est un lecteur de vidéos et de musique pour Windows, en français et en anglais. Il est écrit en Rust et lit les fichiers avec le moteur libVLC. Tout est dans l'installateur : rien d'autre à installer.*

RLC is the new version of **Pylon**, rewritten from scratch. The Python version stays in the history of this repository, under the tag `v0.2.1-alpha`.

![The player](docs/player.png)

## Download

**[Download RLC for Windows](https://github.com/dimitrimabom/RLC/releases)** (64-bit, about 25 MB)

- The playback engine is included. You do not need VLC, and a VLC you already have is left alone.
- It installs for the current user, without administrator rights.
- The installer is not code-signed yet, so Windows may show a warning: "More info", then "Run anyway". The SHA-256 is in the release notes.
- If you have Pylon, the installer uninstalls it. RLC takes over your library, playlists, bookmarks and settings.
- This is still an **alpha**: expect rough edges, and please report them.

## What it does

- Plays most video and audio files, network streams and playlists
- Subtitles (delay, size, colour), audio tracks, equalizer, picture settings, speed, chapters, bookmarks
- Library with folders, playlists, favourites, search and resume, full screen or next to the video
- The waveform of a song or video in the seek bar, and a preview of the picture when you hover it
- Music view, small always-visible window, queue
- Converts to MP4, MKV, MP3, M4A and WAV
- Editable keyboard shortcuts, 10 accent colours, English and French

| Library | Music |
|---|---|
| ![Library](docs/library.png) | ![Music](docs/music.png) |

Not there yet: online subtitle search, recording, discs, light theme, macOS and Linux. RLC does not read DVD and Blu-ray discs.

## Build it

You need Windows, [Rust](https://rustup.rs/) with the MSVC toolchain, and [VLC 3](https://www.videolan.org/vlc/) installed: when there is no `vlc` folder next to `rlc.exe`, RLC uses the engine of the installed VLC.

```powershell
cd app
cargo run --release
```

To make the installer, you also need Python 3, Git Bash and [Inno Setup 6.7](https://jrsoftware.org/isinfo.php):

```sh
cd app && cargo build --release
sh ../setup/construire.sh
```

`setup/moteur.py` copies the parts of VLC that RLC uses. The code comments are in French; questions and pull requests are welcome in English or French.

## Help

- [Report a bug, suggest an idea or ask for help](https://github.com/dimitrimabom/RLC/issues/new/choose)
- [Discussions](https://github.com/dimitrimabom/RLC/discussions)
- Want to take part? See [CONTRIBUTING.md](CONTRIBUTING.md). A Linux version is the most wanted.

## Credits

- **Design:** based on [VLC Redesign (Community)](https://www.figma.com/design/brj874B5fHJXFv7zJ57enB/VLC-Redesign--Community-) by **juxtopposed** ([YouTube](https://www.youtube.com/@juxtopposed), [the video about this design](https://www.youtube.com/watch?v=ERFeOgqk324)). Full credit for the layout and visual language goes to them. The interface icons were exported from that design. If you are its author and would like something changed or removed, please open an issue.
- **Playback:** libVLC, by VideoLAN and contributors.

RLC is independent: it is not made by, affiliated with or endorsed by VideoLAN or juxtopposed. "VLC" and the cone are trademarks of VideoLAN.

## License

RLC is released under the **GNU GPL v3** (see [LICENSE](LICENSE)). The components in the installer and their licenses are listed in [setup/licenses/LISEZMOI.txt](setup/licenses/LISEZMOI.txt).
