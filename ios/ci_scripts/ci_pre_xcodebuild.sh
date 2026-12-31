#!/bin/bash
# Xcode Cloud runs this right before it builds the app. Everything has to be green here first, because Apple waits for no other check, GitHub's included.
set -euo pipefail
. "$(dirname "$0")/gate.sh"
. "$repo/ios/ci_scripts/tools.sh"

changed='Files changed since the commit was fetched, so this would release something else.'
gate
number
untouched "$repo" "$changed"
look settings
[ ! -e "$repo/ios/Local.xcconfig" ] || stop 'ios/Local.xcconfig is here already, and only this script may write it.'

# From here on nothing that runs can see the helper's address or keys.
home=$HELPER_HOME key=$HELPER_KEY runner=$HELPER_RUNNER runner_key=$HELPER_RUNNER_KEY friends=${HELPER_FRIENDS:-} mail=${HELPER_MAIL:-} google=${HELPER_GOOGLE:-} facebook=${HELPER_FACEBOOK:-} plus=${HELPER_PLUS:-}
unset HELPER_HOME HELPER_KEY HELPER_RUNNER HELPER_RUNNER_KEY HELPER_FRIENDS HELPER_MAIL HELPER_GOOGLE HELPER_FACEBOOK HELPER_PLUS

[ "$(uname -s) $(uname -m)" = 'Darwin arm64' ] || stop 'This needs a Mac with Apple silicon, like the tools it fetches.'
case $(xcodebuild -version) in 'Xcode 27.'*) ;; *) stop 'This needs Xcode 27. The workflow says which one it gets.' ;; esac
case $(sw_vers -productVersion) in 27.*) ;; *) stop 'This needs macOS 27, or the core tests have nowhere to run. The workflow says which one it gets.' ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"; git -C "$repo" worktree prune' EXIT
mkdir "$work/home" "$work/tmp"
get_xcodegen "$work" "$work/xcodegen"
get_node "$work" "$work/node"

# Tests, and everything written by somebody else, get no surroundings but these.
alone() { env -i PATH="$work/node/bin:$PATH" HOME="$work/home" TMPDIR="$work/tmp" LANG=en_US.UTF-8 SWYTCHCODE_NO_TELEMETRY=1 ${DEVELOPER_DIR:+DEVELOPER_DIR="$DEVELOPER_DIR"} "$@"; }

# The helper goes first. An older one says nothing to what it doesn't know, and the app would go on without it. Only this script of ours hears where the helper is and the key to it, through its input, and the packages for the tests aren't here yet.
(cd "$repo" && alone ${HTTPS_PROXY:+HTTPS_PROXY="$HTTPS_PROXY" NODE_USE_ENV_PROXY=1} node ios/ci_scripts/understood.mjs < <(printf '%s\n' "$runner" "$runner_key" "$friends")) || exit 1

# All of it happens in a second copy of the same commit, so nothing that a test leaves behind gets into the app.
git -C "$repo" worktree add --quiet --detach "$work/copy" "$CI_COMMIT"
cd "$work/copy"
alone "$work/xcodegen/xcodegen/bin/xcodegen" generate --quiet --spec ios/project.yml
untouched . "ios/SweetWalk.xcodeproj isn't what ios/project.yml makes. Run npm run project, and commit what it changes."
alone HTTPS_PROXY="${HTTPS_PROXY:-}" HTTP_PROXY="${HTTP_PROXY:-}" npm ci --ignore-scripts || stop "The tests' own tools couldn't be fetched."
alone npm test || stop 'npm test is red, so nothing is released.'
alone swift test --package-path ios/SweetWalkKit || stop 'swift test is red, so nothing is released.'
cd "$repo"
untouched . "$changed"

# The app is built with these, and git ignores the file. Without it the last step of the build stops everything.
umask 077
set -o noclobber
# Friends come only with an address for their letters, and with it come the rights they take: their links open the app, their phones can ring this one, and whoever likes can sign in with Apple.
with=()
[ -z "$friends" ] || with=(SWEETWALK_FRIENDS "$friends" SWEETWALK_RIGHTS SweetWalk/Friends.entitlements)
[ -z "$mail" ] || with+=(SWEETWALK_MAIL "$mail")
[ -z "$google" ] || with+=(SWEETWALK_GOOGLE "$google")
[ -z "$facebook" ] || with+=(SWEETWALK_FACEBOOK "$facebook")
[ -z "$plus" ] || with+=(SWEETWALK_PLUS "$plus")
printf '%s = %s\n' SWEETWALK_HOME "$home" SWEETWALK_KEY "$key" SWEETWALK_RUNNER "$runner" SWEETWALK_RUNNER_KEY "$runner_key" SWEETWALK_SHARED YES SWEETWALK_COMMIT "$CI_COMMIT" CURRENT_PROJECT_VERSION "$CI_BUILD_NUMBER" ${with[@]+"${with[@]}"} > ios/Local.xcconfig
echo "All green. Version $VERSION ($CI_BUILD_NUMBER) may be built from ${CI_COMMIT:0:7}."
