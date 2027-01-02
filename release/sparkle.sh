#!/bin/zsh
set -euo pipefail
cd "${0:h}/.."
version=2.11.2
digest=5bf1bedbee125ed4de7fa2499969976ba5bd8e2a5bd0c2e3a6ad8757178ac528
mkdir -p .sparkle
cd .sparkle
archive="Sparkle-$version.tar.xz"
if [[ ! -f "$archive" ]]; then
    curl -fsSL --retry 3 "https://github.com/sparkle-project/Sparkle/releases/download/$version/$archive" -o "$archive.part"
    mv "$archive.part" "$archive"
fi
echo "$digest  $archive" | shasum -a 256 -c -
tar -xf "$archive" Sparkle.framework bin LICENSE
