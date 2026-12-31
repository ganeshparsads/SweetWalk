#!/bin/bash
# The last step of building the app, as ios/project.yml says. Apple uploads whatever comes out of it, even when a later script ends red, so a wrong app has to end the build here.
set -euo pipefail
# Only a release sets either of these. On your own Mac there's nothing to do, unless this copy has been told the final address. Then every release build in it is for the App Store, and is held to what Apple asks for.
if [ "${CI_XCODE_CLOUD:-}" != TRUE ] && [ -z "${SWEETWALK_COMMIT:-}" ]; then
  [ -n "${SWEETWALK_FINAL:-}" ] && [ "${CONFIGURATION:-}" = Release ] || exit 0
  . "$(dirname "$0")/gate.sh"
  look final "${TARGET_BUILD_DIR:?}/${WRAPPER_NAME:?}"
  exit 0
fi
. "$(dirname "$0")/gate.sh"

# Apple promises its variables to the scripts before and after the build, and says nothing about a step inside it. The script before writes the settings only when all of these were right, so one that's missing here counts as what it saw. One that's here is looked at again.
settings=$repo/ios/Local.xcconfig
[ -f "$settings" ] || stop "The checks before the build weren't green, so nothing is released."
seen() { [ -n "${!1+x}" ] || export "$1=$2"; }
line() { sed -n "s/^$1 = //p" "$settings"; }
for name in HOME KEY RUNNER RUNNER_KEY FRIENDS MAIL GOOGLE FACEBOOK; do seen "HELPER_$name" "$(line "SWEETWALK_$name")"; done
seen CI_COMMIT "$(line SWEETWALK_COMMIT)"
seen CI_BUILD_NUMBER "$(line CURRENT_PROJECT_VERSION)"
for right in RELEASES=on CI_BRANCH=main CI_GIT_REF=refs/heads/main CI_START_CONDITION=push CI_XCODEBUILD_ACTION=archive CI_XCODE_SCHEME=SweetWalk CI_PRODUCT_PLATFORM=iOS; do seen "${right%%=*}" "${right#*=}"; done

gate
number
look settings
is CONFIGURATION Release
case " ${SWIFT_ACTIVE_COMPILATION_CONDITIONS:-} " in *' DEBUG '*) stop 'This was built with the parts that are only for us.' ;; esac
# What friends and signing in take is in one file, and it's asked for only if the script before wrote down an address for friends. There's nothing else it may ask for.
[ "${CODE_SIGN_ENTITLEMENTS:-}" = "$(line SWEETWALK_RIGHTS)" ] || stop "The app asks for rights it didn't have before. If it needs them, ios/ci_scripts/inside.py has to know them."
look built "${TARGET_BUILD_DIR:?}/${WRAPPER_NAME:?}"
