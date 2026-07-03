#!/bin/bash
# Builds Super Wispr.app from the Swift package.
set -euo pipefail
cd "$(dirname "$0")"

echo "▸ Compiling (release)…"
swift build -c release

if [ ! -f Resources/AppIcon.icns ]; then
    echo "▸ Generating app icon…"
    swift scripts/make_icon.swift
    iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
    rm -rf Resources/AppIcon.iconset
fi

APP="Super Wispr.app"
echo "▸ Assembling ${APP}..."
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/SuperWispr "$APP/Contents/MacOS/SuperWispr"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

SIGN_IDENTITY="Super Wispr Local Dev"
if security find-identity -v -p codesigning | grep -q "$SIGN_IDENTITY"; then
    echo "▸ Code signing (stable local identity: $SIGN_IDENTITY)…"
    codesign --force -s "$SIGN_IDENTITY" --identifier com.superwispr.app "$APP"
else
    echo "▸ Code signing (ad-hoc — permissions will reset on every rebuild)…"
    codesign --force -s - --identifier com.superwispr.app "$APP"
fi

echo "Built: ${APP}"
