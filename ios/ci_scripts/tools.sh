# What a release fetches, and the only way it may. Each file has a fixed version, and the hash of the one that was checked. A new version needs both lines changed.
XCODEGEN=2.44.1
XCODEGEN_HASH=a2e905fb68446e9bb4008cdfe2e13e3f176d0cbcca828b71770f8e53fca91b73
NODE=24.24.0
NODE_HASH=a729e07b7a04780eaf657544ab0a6d6c25a64a06f835cbc4caf50d9fe4126e14

# <address> <hash> <file>. A file that isn't the one that was checked is never opened, and never kept.
fetch() {
  [ -f "$3" ] || curl --proto '=https' --tlsv1.2 -fsSL --retry 3 -o "$3" "$1" || stop "${1##*/} couldn't be fetched."
  [ "$(shasum -a 256 < "$3" | cut -d ' ' -f 1)" = "$2" ] || { rm -f "$3"; stop "${1##*/} isn't the file whose hash is in ios/ci_scripts/tools.sh."; }
}

# <folder to keep the file in> <folder to open it in>
get_xcodegen() {
  mkdir -p "$1" "$2"
  fetch "https://github.com/yonaskolb/XcodeGen/releases/download/$XCODEGEN/xcodegen.zip" "$XCODEGEN_HASH" "$1/xcodegen-$XCODEGEN.zip"
  unzip -q "$1/xcodegen-$XCODEGEN.zip" -d "$2"
}
get_node() {
  mkdir -p "$1" "$2"
  fetch "https://nodejs.org/dist/v$NODE/node-v$NODE-darwin-arm64.tar.gz" "$NODE_HASH" "$1/node-$NODE.tar.gz"
  tar -xzf "$1/node-$NODE.tar.gz" -C "$2" --strip-components 1
}
