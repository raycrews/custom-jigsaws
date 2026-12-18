#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
mkdir -p build/{windows,macos,linux} dist
touch build/.gdignore dist/.gdignore
"$godot" --headless --import
"$godot" --headless --script res://tests/run.gd
"$godot" --headless --export-release 'Windows Desktop' build/windows/CustomJigsaws.exe
"$godot" --headless --export-release macOS 'build/macos/Custom Jigsaws.app'
"$godot" --headless --export-release Linux build/linux/custom-jigsaws
for target in windows macos; do
  mkdir -p "build/$target/Licenses"
  cp LICENSE packaging/Godot-*.txt assets/fonts/*-OFL.txt "build/$target/Licenses/"
done
(cd build/windows && zip -q -r ../../dist/CustomJigsaws-windows-x86_64.zip CustomJigsaws.exe CustomJigsaws.pck Licenses)
(cd build/macos && zip -q -r -y ../../dist/CustomJigsaws-macos-universal.zip 'Custom Jigsaws.app' Licenses)
