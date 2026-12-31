# Gizlet Live

Gizlet Live is a live TV and radio player for Gizlet handhelds, and an example of a
Flutter app packaged with [`flutter_gizlet`](https://github.com/gizlet/flutter_gizlet).
It ships preset channels from broadcasters' public streams. Players can add their
own HLS, MP3 or AAC streams, or import an M3U playlist.

Install Gizlet Live from its [Gizlet Store page](https://gizlet.io/github.com/gizlet/live).

The whole UI works with the handheld's D-pad, A and B buttons through
[`gizlet/device-input`](https://github.com/gizlet/device-input). On a computer
(Chrome preview or native macOS), the default keyboard controls are Arrows or
W A S D for the D-pad, Space, Enter or K for A, and Backspace or J for B
(Escape, Tab, F1–F12 and modifier keys are reserved for the browser and
system). The add form also accepts typing and paste.

## Run on a computer

Install Flutter **3.47.0** on `PATH` or set `FLUTTER_SDK` to the SDK directory.
Use Chrome for the web preview or Xcode for a native macOS run.

```sh
./scripts/dev.sh run    # Chrome preview; see the note below
./scripts/dev.sh build  # writes build/web/
./scripts/dev.sh test   # analysis and tests
flutter run -d macos    # native macOS; needs Xcode and Flutter on PATH
```

The app draws a 640×480 handheld screen and scales it to the window.
Its text uses the fonts in `assets/fonts`, the Launcher's Inter and Droid Sans
Fallback for Chinese, because Gizlet runtime 1 has no system fonts. The UI
follows the profile language in `GIZLET_LANG` on the device and the system
locale elsewhere.

The Chrome preview plays HLS with the browser's own player, which cannot play
audio-only HLS such as the CNR stations. The macOS and handheld builds can.

## Build for Gizlet

Run this on ARM64 Linux with `git`, `curl`, `unzip`, `xz` (`xz-utils`), and `strings` (`binutils`):

```sh
./scripts/dev.sh package
```

The package command bootstraps Flutter 3.47.0 unless `FLUTTER_SDK` is set, and
packages the app with `flutter_gizlet` `v0.4.2` (`--logical-size=640x480` so
the handheld display controller scales the 640×480 canvas to the panel in
hardware).

The runner (`gizlet/flutter-pi`) enables GStreamer audio/video playback with
DMA-BUF zero-copy and fullscreen DRM video overlay, links against the
GStreamer libraries in Gizlet OS Runtime 1, and links
[`gizlet-device-input`](https://github.com/gizlet/device-input) `v2.3.0` to
stream mapped controls over the `gizlet/input` event channel to
`GizletInputScope`, respecting `GIZLET_INPUT_CONFIG` and `GIZLET_SWAP_AB`.
Use Gizlet OS 0.4.12 or newer for handheld playback. Stream availability
depends on the broadcaster and network. The handheld player stays at the live
edge and ignores the default video controller's seek requests, which can block
the HLS pipeline during startup.

The `.gzl` package is written under `dist/`. The Store package targets the
handheld's ARM64 Linux runtime, including `flutter-pi` and its GStreamer
plugins. The desktop and web commands above are for local development.

Every push to `main` publishes a development release with version
`<version>-dev.<CI run number>` to the Store's dev channel. Pull requests
build and test the package. To publish a stable release, push `v<version>`
on a commit in `main` whose `gizlet.toml` declares that version, then open
a pull request that raises the plain version in `gizlet.toml`.

## Background playback

`gizlet.toml` declares `background = ["audio"]`, so on Gizlet OS the FN menu
offers "Home, keep playing" while a channel plays, and Live keeps playing
from the home screen. Live reports what plays through `GizletMediaSession`
from `flutter_gizlet` (`lib/src/media_session.dart`): the channel name as the
title, its tagline (group or genre) as the subtitle, its badge (rendered to a
PNG in `$GIZLET_SAVE_DIR/cache/art`) as the cover, and the TV or radio
channels as the list under 频道 / Channels. Previous, next and choosing a
channel on the Now Playing page switch channels. Streams are live, so there
is no progress bar. A pause from the system (headphones unplugged, another
app starting to play) stops the stream but keeps the channel, and play tunes
it in again at the live edge. Other platforms ignore all of this.

## Pull requests

Gizlet triage requests CI and Codex review when a repository pull request is
opened or updated. Repository writers can rerun either check by posting `/ci`
or `/codex-review` on its own line in a new pull request comment.

## Controls

| Button | Default keys | Lists | Fullscreen | Keyboard |
| --- | --- | --- | --- | --- |
| D-pad | Arrows, W A S D | Move focus | Change channel | Move key |
| A | Space, Enter, K | Play, then fullscreen (TV) or stop (radio) | Toggle info | Type key |
| B | Backspace, J | Stop, then go to the tabs | Back | Done |

Escape, Tab, F1–F12 and modifier keys belong to the browser and the system and
are never bound as Gizlet buttons. While the on-screen keyboard is open,
printable keys type directly, Backspace deletes, Enter finishes, and
Ctrl/Cmd+V pastes.

## Channels

Presets are in `lib/src/presets.dart`. Add only streams the broadcaster publishes
for public playback, and check each one plays before adding it.

[KiKA](https://www.kika.de/live/live-100) is a German-language children's channel.
Outside Germany, the broadcaster may show an availability notice instead of the
current programme.

[Zarok TV](https://zaroktv.com.tr/) is a Kurdish-language children's channel.
The preset uses the official Kurmanji livestream.

Channels a player adds are stored in `library.json` in the save directory:
`$GIZLET_SAVE_DIR` on the handheld,
`~/Library/Application Support/io.gizlet.live` on macOS and
`$XDG_DATA_HOME/io.gizlet.live` on Linux. On the Add tab, players can also open
**Add from phone** to display a local QR code and LAN URL (running a temporary
`dart:io` HTTP server only while the overlay is open) and paste single stream
URLs or upload/paste an M3U playlist from a phone browser on the same Wi-Fi.
To import a playlist from disk, save it as `channels.m3u` in the same directory
and choose **Import to TV** or **Import to Radio** on the Add tab. Entries
marked with `radio="true"`, a radio group title (such as “radio”, “电台”, or
“广播”), or an audio-only stream URL (such as `.mp3` or `.aac`) are
automatically classified as radio; re-importing into the other section moves
existing custom channels there.

## Key files

- `lib/src/app.dart`: app root, 640×480 canvas and `GizletInputScope`.
- `assets/fonts/`: bundled fonts and their licenses.
- `store/`: the full-bleed icon, repeating card shell pattern, and Store screenshot.
- `lib/src/ui/shell.dart`: tabs, focus hand-off, hints and fullscreen.
- `lib/src/ui/browser.dart`: channel lists and the TV and radio panels.
- `lib/src/ui/add_page.dart`, `lib/src/ui/keyboard.dart`, and
  `lib/src/ui/qr_import_overlay.dart`: add form, on-screen keyboard, and phone
  QR import overlay.
- `lib/src/lan_import/`: temporary LAN HTTP server (`dart:io` with web stub)
  and offline mobile web page for phone QR import.
- `lib/src/library.dart`, `lib/src/channel.dart`: channel model, storage and
  M3U parsing.
- `lib/src/player.dart`: playback through the official `video_player` package.
- `lib/src/media_session.dart`, `lib/src/art/`: the Gizlet media session and
  its cover art.
- `macos/Runner/*.entitlements`, `macos/Runner/Info.plist`: network access,
  including plain HTTP streams.

## License

Gizlet Live is released under the [MIT License](LICENSE). The fonts in
`assets/fonts/` keep their own licenses, which are stored beside them.
