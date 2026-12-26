#!/bin/zsh
# One-time setup for the motion tools. Everything here is free.
#   Blender (GPL)                      brew install --cask blender
#   MPFB2 add-on 2.0.18 (GPL-3.0+)     https://extensions.blender.org/add-ons/mpfb/
#   MakeHuman system assets (CC0)      https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html
# The downloads go into tools/motion/vendor (not in git).
set -euo pipefail
cd "$(dirname "$0")"
B=/Applications/Blender.app/Contents/MacOS/Blender
[ -x "$B" ] || brew install --cask blender
mkdir -p vendor
[ -f vendor/mpfb.zip ] || curl -L -o vendor/mpfb.zip \
  "https://extensions.blender.org/download/sha256:c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad/add-on-mpfb-v2.0.18.zip"
echo "c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad  vendor/mpfb.zip" | shasum -a 256 -c -
[ -f vendor/system_assets.zip ] || curl -L -o vendor/system_assets.zip \
  "https://files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip"
"$B" -b --command extension install-file -r user_default -e vendor/mpfb.zip
VER=$("$B" -b --version | head -1 | sed -E 's/Blender ([0-9]+\.[0-9]+).*/\1/')
DATA="$HOME/Library/Application Support/Blender/$VER/extensions/.user/user_default/mpfb/data"
mkdir -p "$DATA"
unzip -qo vendor/system_assets.zip -d "$DATA"
echo "Ready. Assets in: $DATA"
