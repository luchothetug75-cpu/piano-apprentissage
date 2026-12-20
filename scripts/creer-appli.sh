#!/bin/bash
# Fabrique « Piano Apprentissage.app » et l'installe dans le dossier Applications de l'utilisateur.
# Usage : ./scripts/creer-appli.sh   (depuis n'importe où)
set -euo pipefail

RACINE="$(cd "$(dirname "$0")/.." && pwd)"
NOM="Piano Apprentissage"
DESTINATION="$HOME/Applications"
APPLI="$DESTINATION/$NOM.app"

cd "$RACINE"
echo "Compilation (version optimisée)…"
swift build -c release --product PianoApp
BINAIRE="$(swift build -c release --product PianoApp --show-bin-path)/PianoApp"

echo "Création de l'appli…"
mkdir -p "$DESTINATION"
rm -rf "$APPLI"
mkdir -p "$APPLI/Contents/MacOS" "$APPLI/Contents/Resources"
cp "$BINAIRE" "$APPLI/Contents/MacOS/PianoApp"
cp -R "$RACINE/Exemples" "$APPLI/Contents/Resources/Exemples"

VERSION="$(git -C "$RACINE" rev-parse --short HEAD 2>/dev/null || echo dev)"
cat > "$APPLI/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$NOM</string>
    <key>CFBundleDisplayName</key><string>$NOM</string>
    <key>CFBundleIdentifier</key><string>local.manu.piano-apprentissage</string>
    <key>CFBundleExecutable</key><string>PianoApp</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleDevelopmentRegion</key><string>fr</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.music</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Icône : un emoji piano rendu en image, si les outils macOS sont disponibles.
if command -v iconutil >/dev/null && command -v sips >/dev/null; then
    TEMP="$(mktemp -d)"
    if swift "$RACINE/scripts/icone.swift" "$TEMP/icone.png" 2>/dev/null; then
        mkdir -p "$TEMP/icone.iconset"
        for taille in 16 32 128 256 512; do
            sips -z $taille $taille "$TEMP/icone.png" --out "$TEMP/icone.iconset/icon_${taille}x${taille}.png" >/dev/null
            double=$((taille * 2))
            sips -z $double $double "$TEMP/icone.png" --out "$TEMP/icone.iconset/icon_${taille}x${taille}@2x.png" >/dev/null
        done
        iconutil -c icns "$TEMP/icone.iconset" -o "$APPLI/Contents/Resources/AppIcon.icns"
        /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APPLI/Contents/Info.plist"
    fi
    rm -rf "$TEMP"
fi

# Signature locale (sans compte développeur) pour que macOS accepte de lancer l'appli.
codesign --force --deep --sign - "$APPLI"

echo ""
echo "✅ Appli installée : $APPLI"
echo "   Ouvre-la depuis le Launchpad, Spotlight (« Piano Apprentissage ») ou le Finder, et garde-la dans le Dock si tu veux."
