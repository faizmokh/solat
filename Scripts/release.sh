#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

derived=build/DerivedData
app="build/export/Solat.app"
tools="$derived/SourcePackages/artifacts/sparkle/Sparkle/bin"
info() {
    plutil -extract "$1" raw "$app/Contents/Info.plist"
}

version=$(info CFBundleShortVersionString)
account=$(info CFBundleIdentifier)
feed=$(info SUFeedURL)
repo=${feed%/releases/latest/download/appcast.xml}
[[ "$repo" != "$feed" && "$repo" == https://github.com/* ]] || exit 1
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
codesign --verify --deep --strict "$app"
if [[ -e "$app/Contents/Resources/AdhanMadinah.caf" ]]; then
    echo "Unlicensed recording in app bundle. Clean the build before releasing." >&2
    exit 1
fi
mkdir -p build
case "${1:-}" in
    --preview) output=$(mktemp -d build/preview.XXXXXX) ;;
    "")
        : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to the notarytool Keychain profile}"
        output=$(mktemp -d build/release.XXXXXX)
        ditto -c -k --keepParent "$app" "$output/submission.zip"
        xcrun notarytool submit "$output/submission.zip" --keychain-profile "$NOTARY_PROFILE" \
            --wait --output-format json > "$output/notarization.json"
        cat "$output/notarization.json"
        [[ "$(plutil -extract status raw "$output/notarization.json")" == Accepted ]] || exit 1
        xcrun stapler staple "$app"
        xcrun stapler validate "$app"
        ;;
    *) exit 2 ;;
esac

mkdir "$output/assets" "$output/Casks"
zip="$output/assets/Solat-$version.zip"
ditto -c -k --keepParent "$app" "$zip"
"$tools/generate_appcast" --account "$account" --maximum-deltas 0 \
    --download-url-prefix "$repo/releases/download/v$version/" "$output/assets"
feedfile="$output/assets/appcast.xml"
signature=$(xmllint --xpath 'string(//enclosure/@*[local-name()="edSignature"])' "$feedfile")
swift - "$(info SUPublicEDKey)" "$signature" "$zip" <<'SWIFT'
import CryptoKit
import Foundation

let args = CommandLine.arguments
guard let bytes = Data(base64Encoded: args[1]),
      let signature = Data(base64Encoded: args[2]),
      let key = try? Curve25519.Signing.PublicKey(rawRepresentation: bytes),
      let archive = try? Data(contentsOf: URL(fileURLWithPath: args[3])),
      key.isValidSignature(signature, for: archive) else {
    print("The archive signature does not match Solat’s Sparkle public key.")
    exit(1)
}
SWIFT

cat > "$output/Casks/solat.rb" <<CASK
cask "solat" do
  version "$version"
  sha256 "$(shasum -a 256 "$zip" | cut -d ' ' -f 1)"

  url "$repo/releases/download/v#{version}/Solat-#{version}.zip"
  name "Solat"
  desc "Prayer times in the menu bar and MacBook notch"
  homepage "$repo"

  auto_updates true
  depends_on macos: :sequoia

  app "Solat.app"
  binary "#{appdir}/Solat.app/Contents/MacOS/solat-cli", target: "solat"
end
CASK
echo "Prepared $output for v$version"
