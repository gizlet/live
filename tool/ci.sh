#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
root=$PWD
mode=${1:-test}
case "$mode" in
  test|package) ;;
  *) printf 'Usage: bash tool/ci.sh [test|package]\n' >&2; exit 2 ;;
esac

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export FLUTTER_SUPPRESS_ANALYTICS=true
export PUB_HOSTED_URL=${PUB_HOSTED_URL:-https://pub.flutter-io.cn}

if [[ -n ${FLUTTER_SDK:-} ]]; then
  flutter="$FLUTTER_SDK/bin/flutter"
  dart="$FLUTTER_SDK/bin/dart"
elif [[ "$mode" == test ]] && command -v flutter >/dev/null; then
  flutter=flutter
elif [[ $(uname -s) == Linux && $(uname -m) == aarch64 ]]; then
  flutter_sdk="$scratch/flutter"
  git clone --quiet --depth 1 --branch 3.47.0 https://github.com/flutter/flutter.git "$flutter_sdk"
  engine=$(cat "$flutter_sdk/bin/internal/engine.version")
  sdk_cache="$flutter_sdk/bin/cache"
  mkdir -p "$sdk_cache"
  curl -fsSL --retry 4 --connect-timeout 20 \
    "https://storage.googleapis.com/flutter_infra_release/flutter/$engine/dart-sdk-linux-arm64.zip" \
    -o "$sdk_cache/dart-sdk.zip"
  printf 'd4fd5a3b84435073018be7175a31abffbaf6317a082981d7639350bcc4ea8f73  %s\n' \
    "$sdk_cache/dart-sdk.zip" | sha256sum --check
  unzip -q "$sdk_cache/dart-sdk.zip" -d "$sdk_cache"
  rm "$sdk_cache/dart-sdk.zip"
  printf '%s\n' "$engine" > "$sdk_cache/engine-dart-sdk.stamp"
  flutter="$flutter_sdk/bin/flutter"
  dart="$flutter_sdk/bin/dart"
else
  printf 'Install Flutter 3.47.0 and add it to PATH or set FLUTTER_SDK.\n' >&2
  exit 2
fi
"$flutter" --version
"$flutter" pub get --enforce-lockfile
"$flutter" analyze --no-pub
"$flutter" test --no-pub

if [[ "$mode" == test ]]; then
  exit
fi

packager="$scratch/flutter_gizlet"
flutter_gizlet_commit=6603bbe9d5d6978ffdba2d734aa86ec58715d0da
git init -q "$packager"
git -C "$packager" fetch -q --depth 1 https://github.com/gizlet/flutter_gizlet.git \
  "$flutter_gizlet_commit"
git -C "$packager" checkout -q --detach FETCH_HEAD
test "$(git -C "$packager" rev-parse HEAD)" = "$flutter_gizlet_commit"
git -C "$packager" apply "$root/tool/media-runtime.patch"
bash "$packager/tool/native-dependencies.sh" \
  libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev
GIZLET_VIDEO_BUFFERING_PATCH="$root/tool/video-buffering.patch" \
  bash "$packager/tool/build-runtime.sh" "$scratch/runtime"
(cd "$packager" && "$dart" pub get)
"$dart" --packages="$packager/.dart_tool/package_config.json" \
  "$packager/bin/flutter_gizlet.dart" build --arch=arm64 --cpu=generic --release \
  --output dist --runtime "$scratch/runtime/flutter-gizlet-runtime-arm64.zip"

version=$(python3 -c 'import tomllib; print(tomllib.load(open("gizlet.toml", "rb"))["version"])')
package="dist/io.gizlet.live-$version-aarch64-unknown-linux-gnu-lite.gzl"
unzip -q "$package" -d "$scratch/package"
(
  cd "$scratch/package"
  sha256sum --strict --check CHECKSUMS
  python3 - "$version" <<'PY'
import json
import sys
from pathlib import Path

actual = json.loads(Path('manifest.json').read_text())['version']
if actual != sys.argv[1]:
    sys.exit(f'Packaged version {actual!r} differs from gizlet.toml {sys.argv[1]!r}')
PY
  test -s runtime-notices/gizlet-device-input.txt
  strings flutter-pi > "$scratch/runner-strings"
  grep -Fx 'gizlet/input' "$scratch/runner-strings"
  grep -Fx 'gizlet input' "$scratch/runner-strings"
  grep -Fx 'flutter-pi/gstreamerVideoPlayer' "$scratch/runner-strings"
  grep -Fx 'xyz.luan/audioplayers' "$scratch/runner-strings"
)
