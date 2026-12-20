#!/bin/sh
# Build a local development bundle without installing or launching it.
set -eu
cd "$(dirname "$0")/.."
build_product() {
    swift build --disable-automatic-resolution --product "$1"
}
build_product BarKitExample
bin=$(swift build --disable-automatic-resolution --show-bin-path)
app="build/BarKitExample.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "Examples/BarKitExample/Info.plist" "$contents/Info.plist"
cp "$bin/BarKitExample" "$contents/MacOS/BarKitExample"
printf 'Built %s\n' "$app"
