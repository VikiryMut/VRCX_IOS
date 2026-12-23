#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen not found; installing with Homebrew..."
  brew install xcodegen
fi

xcodegen generate

xcodebuild \
  -project VRCXApp.xcodeproj \
  -scheme VRCXApp \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

rm -rf Payload VRCXApp.ipa
mkdir -p Payload
cp -R build/Build/Products/Release-iphoneos/VRCXApp.app Payload/
zip -qr VRCXApp.ipa Payload

echo "Built $(pwd)/VRCXApp.ipa"
