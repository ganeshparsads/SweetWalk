#!/bin/bash
# Xcode Cloud runs this when Apple has signed the app. If it ends red the build reaches no tester, because the workflow hands out only what came through here.
set -euo pipefail
. "$(dirname "$0")/gate.sh"

gate
number
look settings
is CI_XCODEBUILD_EXIT_CODE 0
[ -d "${CI_APP_STORE_SIGNED_APP_PATH:-}" ] || stop "There's no app signed for TestFlight. The workflow has to prepare it for TestFlight, internal testing only."
set -- "$CI_APP_STORE_SIGNED_APP_PATH"/*.ipa
[ $# = 1 ] && [ -f "$1" ] || stop 'There has to be one signed app, and only one.'

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
unzip -q "$1" -d "$work"
look signed "$work/Payload/SweetWalk.app"

# Testers read this above the build.
mkdir -p "$repo/ios/TestFlight"
echo "Version $VERSION, build $CI_BUILD_NUMBER, made from commit ${CI_COMMIT:0:7}." > "$repo/ios/TestFlight/WhatToTest.en-US.txt"
echo "What Apple signed is what was checked. Version $VERSION ($CI_BUILD_NUMBER), made from ${CI_COMMIT:0:7}."
