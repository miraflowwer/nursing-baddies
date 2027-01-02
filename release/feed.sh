#!/bin/zsh
set -euo pipefail
cd "${0:h}/.."
archive="build/Nursing.Baddies.zip"
number=$(plutil -extract CFBundleVersion raw "Nursing Baddies.app/Contents/Info.plist")
[[ $number == <-> ]] || exit 1
signer=.sparkle/bin/sign_update
if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
    signature=$(print -rn -- "${SPARKLE_PRIVATE_KEY:?}" | "$signer" --ed-key-file - -p "$archive")
else
    signature=$("$signer" --account nursing-baddies-release -p "$archive")
fi
publicKey=$(plutil -extract SUPublicEDKey raw "Nursing Baddies.app/Contents/Info.plist")
swift - "$archive" "$signature" "$publicKey" <<'SWIFT'
import Foundation
import CryptoKit

let archive = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
guard let signature = Data(base64Encoded: CommandLine.arguments[2]),
      let raw = Data(base64Encoded: CommandLine.arguments[3]),
      try Curve25519.Signing.PublicKey(rawRepresentation: raw).isValidSignature(signature, for: archive)
else { exit(1) }
SWIFT
url="https://github.com/miraflowwer/nursing-baddies/releases/download/build-$number/Nursing.Baddies.zip"
cat > build/appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Nursing Baddies</title>
    <item>
      <title>1.0.$number</title>
      <sparkle:version>$number</sparkle:version>
      <sparkle:shortVersionString>1.0.$number</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>26.0</sparkle:minimumSystemVersion>
      <enclosure url="$url" length="$(stat -f %z "$archive")" type="application/octet-stream" sparkle:edSignature="$signature"/>
    </item>
  </channel>
</rss>
XML
xmllint --noout build/appcast.xml
