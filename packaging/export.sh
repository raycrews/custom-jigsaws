#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
mkdir -p build/{macos,linux} dist
touch build/.gdignore dist/.gdignore
"$godot" --headless --import
"$godot" --headless --script res://tests/run.gd
"$godot" --headless --export-release 'Windows Desktop' dist/CustomJigsaws.exe
"$godot" --headless --export-release macOS 'build/macos/Custom Jigsaws.app'
"$godot" --headless --export-release Linux build/linux/custom-jigsaws
mkdir -p build/macos/Licenses
cp LICENSE assets/licenses/Godot-*.txt assets/fonts/*-OFL.txt build/macos/Licenses/
(cd build/macos && zip -q -r -y ../../dist/CustomJigsaws-macos-universal.zip 'Custom Jigsaws.app' Licenses)
