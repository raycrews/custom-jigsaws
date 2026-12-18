#!/usr/bin/env bash
# Package the already exported x86_64 Godot executable. No compiler or SDK required.
set -euo pipefail
cd "$(dirname "$0")/.."
app=io.github.raycrews.CustomJigsaws
runtime=25.08
mkdir -p dist
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
root="$work/app"
install -Dm755 build/linux/custom-jigsaws "$root/files/bin/custom-jigsaws"
install -Dm644 "packaging/$app.desktop" "$root/files/share/applications/$app.desktop"
install -Dm644 assets/icon.svg "$root/files/share/icons/hicolor/scalable/apps/$app.svg"
install -Dm644 -t "$root/files/share/licenses/$app" LICENSE assets/licenses/Godot-*.txt assets/fonts/*-OFL.txt
cat > "$root/metadata" <<EOF
[Application]
name=$app
runtime=org.freedesktop.Platform/x86_64/$runtime
sdk=org.freedesktop.Sdk/x86_64/$runtime
command=custom-jigsaws
EOF
flatpak build-finish --share=ipc --socket=x11 --socket=wayland --device=dri \
  --filesystem=xdg-pictures:ro "$root"
flatpak build-export --arch=x86_64 "$work/repo" "$root" stable
flatpak build-bundle --arch=x86_64 --runtime-repo=https://flathub.org/repo/flathub.flatpakrepo \
  "$work/repo" dist/CustomJigsaws-linux-x86_64.flatpak "$app" stable
