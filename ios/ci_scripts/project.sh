#!/bin/bash
# npm run project: makes ios/SweetWalk.xcodeproj from ios/project.yml, with the one version of XcodeGen that a release compares it with.
set -euo pipefail
. "$(dirname "$0")/gate.sh"
. "$repo/ios/ci_scripts/tools.sh"
open=$(mktemp -d)
trap 'rm -rf "$open"' EXIT
get_xcodegen "$repo/.build" "$open"
"$open/xcodegen/bin/xcodegen" generate --spec "$repo/ios/project.yml"
