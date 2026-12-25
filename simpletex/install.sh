#!/usr/bin/env bash
# Packs this extension with Mozilla's PDF engine (pdf.js) and installs it in VS Code. Run it again after a change.
set -eu
cd "$(dirname "$(realpath "$0")")"
version=6.5.438
sum=vg8Pw1x+AFKy4AMDvhuWl5cOYV8d698UoEANoFFhc79hqXDnZQqnOXoxw3HG907WHOg1JYOvLhP756boddFxpA==
cache=${XDG_CACHE_HOME:-$HOME/.cache}/simpletex
file=$cache/pdfjs-dist-$version.tgz
right() { [ "$(openssl dgst -sha512 -binary "$file" 2> /dev/null | base64 -w0)" = "$sum" ]; }
mkdir -p "$cache"
right || curl -sSfL -m 90 -o "$file" "https://registry.npmjs.org/pdfjs-dist/-/pdfjs-dist-$version.tgz"
right || { echo "The download of pdf.js has a wrong checksum: $file"; exit 1; }

folder=$(mktemp -d); trap 'rm -rf "$folder"' EXIT
mkdir -p "$folder/extension/pdfjs"
cp package.json extension.js viewer.mjs viewer.css "$folder/extension/"
tar xzf "$file" -C "$folder"
cd "$folder"
cp package/LICENSE package/build/pdf.min.mjs package/build/pdf.worker.min.mjs extension/pdfjs/
cp -r package/{cmaps,standard_fonts,wasm,iccs} extension/pdfjs/
python3 -c 'import shutil; shutil.make_archive("simpletex", "zip", ".", "extension")'
mv simpletex.zip simpletex.vsix
code --install-extension simpletex.vsix --force
