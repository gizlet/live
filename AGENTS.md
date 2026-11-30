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
- Keep every screen usable on the 640×480 canvas with D-pad, A, and B or their keyboard equivalents. The runner applies the Launcher's A/B swap before sending Flutter key events.
- Persist handheld state under `GIZLET_SAVE_DIR` and use `GIZLET_LANG` for the device UI language. Bundle UI fonts with their licenses and record their sources in [ASSETS.md](ASSETS.md).
- Keep the Store icon full-bleed and the shell pattern separate. Capture screenshots from the running app. A changed version in `gizlet.toml` on `main` publishes through CI, so bump it only for a requested release.
- Keep this file and the README current when commands, controls, or project layout change.

Migrated with [gizlet-dev](https://github.com/gizlet/skill/tree/e51f842bf5e0f3e3bcbe7028980e4a9e089e20c4/skills/gizlet-dev).
