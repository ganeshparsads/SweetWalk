# What the scripts beside it share. Everything here stops the release when something is missing or different, and says which thing it was but never what it held.
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

stop() { printf 'error: %s\n' "$1" >&2; exit 1; }
is() { [ "${!1:-}" = "$2" ] || stop "$1 isn't $2, so nothing is released."; }

# Only main, only an archive, and only because somebody pushed or pressed Start. The workflow at Apple is set the same way, but a setting is changed quickly.
gate() {
  is CI_XCODE_CLOUD TRUE
  case ${RELEASES:-} in
    on) ;;
    off) stop 'Releases are paused. RELEASES in the workflow has to be on again first.' ;;
    *) stop 'RELEASES in the workflow has to be on or off.' ;;
  esac
  is CI_BRANCH main
  is CI_GIT_REF refs/heads/main
  [ -z "${CI_TAG:-}" ] || stop 'This was started by a tag, and only main is released.'
  # A fork can call its branch main too, so the name alone doesn't say enough.
  local name
  for name in ${!CI_PULL_REQUEST_@}; do [ -z "${!name}" ] || stop 'This is a pull request, and only main is released.'; done
  case ${CI_START_CONDITION:-} in
    push | manual) ;;
    manual_rebuild) stop 'A rebuild can come with a number that Apple already has. Start a new build of main instead.' ;;
    *) stop 'Only a push to main or the Start Build button makes a release.' ;;
  esac
  is CI_XCODEBUILD_ACTION archive
  is CI_XCODE_SCHEME SweetWalk
  is CI_PRODUCT_PLATFORM iOS
  [[ ${CI_COMMIT:-} =~ ^[0-9a-f]{40}$ ]] || stop "CI_COMMIT isn't a commit, so nothing is released."
  [ "$(git -C "$repo" rev-parse HEAD)" = "$CI_COMMIT" ] || stop "What's here isn't the commit this release is for."
}

# Apple refuses a number that isn't higher than the last one of the same version, and says so only after the build.
number() {
  local theirs highest rest
  VERSION=$(sed -n 's/^MARKETING_VERSION = //p' "$repo/ios/SweetWalk.xcconfig")
  [[ $VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || stop 'ios/SweetWalk.xcconfig has to name one version, such as 0.1.1.'
  [[ ${CI_BUILD_NUMBER:-} =~ ^[1-9][0-9]{0,17}$ ]] || stop "CI_BUILD_NUMBER isn't a whole number."
  while read -r theirs highest rest || [ -n "$theirs" ]; do
    case $theirs in '' | '#'*) continue ;; esac
    if [ "$theirs" = "$VERSION" ]; then
      [ "$CI_BUILD_NUMBER" -gt "$highest" ] || stop "Version $VERSION already has a build $highest, so $CI_BUILD_NUMBER is too low. docs/releasing.md says how to set the next number."
    else
      [ "$(printf '%s\n' "$theirs" "$VERSION" | sort -t . -k 1,1n -k 2,2n -k 3,3n | tail -n 1)" = "$VERSION" ] || stop "Version $VERSION comes before $theirs, which testers already have."
    fi
  done < "$repo/ios/ci_scripts/by-hand.txt"
  export VERSION
}

# <folder> <what to say>. Everything in it is as it is in the commit.
untouched() { local changed; changed=$(git -C "$1" status --porcelain) && [ -z "$changed" ] || stop "$2"; }

look() { python3 -I "$repo/ios/ci_scripts/inside.py" "$@" || exit 1; }
