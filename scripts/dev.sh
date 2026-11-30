#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ $# != 1 ]]; then
  printf 'Usage: ./scripts/dev.sh {run|build|test|package}\n' >&2
  exit 2
fi

flutter=flutter
if [[ -n ${FLUTTER_SDK:-} ]]; then
  flutter="$FLUTTER_SDK/bin/flutter"
fi

case "$1" in
  run|build)
    export PUB_HOSTED_URL=${PUB_HOSTED_URL:-https://pub.flutter-io.cn}
    "$flutter" pub get --enforce-lockfile
    if [[ $1 == run ]]; then
      exec "$flutter" run --no-pub -d chrome
    fi
    exec "$flutter" build web --no-pub
    ;;
  test)
    exec bash tool/ci.sh test
    ;;
  package)
    if [[ $(uname -s) != Linux || $(uname -m) != aarch64 ]]; then
      printf 'Use an ARM64 Linux host or the Store release workflow to build the handheld package.\n' >&2
      exit 2
    fi
    exec bash tool/ci.sh package
    ;;
  *)
    printf 'Usage: ./scripts/dev.sh {run|build|test|package}\n' >&2
    exit 2
    ;;
esac
