#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
mkdir -p build/{windows,macos,linux} dist
touch build/.gdignore dist/.gdignore
"$godot" --headless --import
"$godot" --headless --script res://tests/run.gd
"$godot" --headless --export-release 'Windows Desktop' build/windows/CustomPuzzles.exe
"$godot" --headless --export-release macOS 'build/macos/Custom Puzzles.app'
"$godot" --headless --export-release Linux build/linux/custom-puzzles
for target in windows macos; do
  mkdir -p "build/$target/Licenses"
  cp LICENSE packaging/Godot-*.txt assets/fonts/*-OFL.txt "build/$target/Licenses/"
done
(cd build/windows && zip -q -r ../../dist/CustomPuzzles-windows-x86_64.zip CustomPuzzles.exe CustomPuzzles.pck Licenses)
(cd build/macos && zip -q -r -y ../../dist/CustomPuzzles-macos-universal.zip 'Custom Puzzles.app' Licenses)
