# Gizlet Live

Live is a TV and radio player for Gizlet handhelds. See [README.md](README.md) for setup, controls, and key files.

## Commands

Run `./scripts/dev.sh test` before committing. For changes to package inputs, also run `./scripts/dev.sh package` on an ARM64 Linux build host.

| Command | Does |
| --- | --- |
| `./scripts/dev.sh run` | Runs the keyboard-friendly Chrome preview. |
| `./scripts/dev.sh build` | Builds the Flutter web app into `build/web/`. |
| `./scripts/dev.sh test` | Runs Flutter analysis and tests with the committed lockfile. |
| `./scripts/dev.sh package` | Builds and checks the handheld `.gzl` package in `dist/`. |

## Gizlet rules

- Use Flutter 3.47.0. Keep the app ID, declared target and tier, and save format compatible with published releases.
- Keep every screen usable on the 640×480 canvas with D-pad, A, and B through `GizletInputScope` and `GizletButtonIntent` (`gizlet_device_input` on Gizlet OS and web; `DesktopGizletInput` fallback for local native desktop runs). Never bind Escape, Tab, F1–F12, or modifier keys as Gizlet buttons, and never read `GIZLET_SWAP_AB` in the app.
- Persist handheld state under `GIZLET_SAVE_DIR` and use `GIZLET_LANG` for the device UI language. Bundle UI fonts with their licenses and record their sources in [ASSETS.md](ASSETS.md).
- Keep `background = ["audio"]` in `gizlet.toml` and report playback through `flutter_gizlet`'s `GizletMediaSession` (`lib/src/media_session.dart`), so the channel keeps playing from the home screen. See [Background playback](README.md#background-playback).
- Keep the Store icon full-bleed and the shell pattern separate. Capture screenshots from the running app.
- Every push to `main` publishes `<version>-dev.<run number>` to the Store's dev channel. A `v<version>` tag on a commit in `main` publishes stable. Keep the version in `gizlet.toml` plain and raise it after a stable tag or for an agreed release.
- Keep this file and the README current when commands, controls, or project layout change.

Gizlet app conventions: [gizlet-dev](https://github.com/gizlet/skill/tree/main/skills/gizlet-dev).
