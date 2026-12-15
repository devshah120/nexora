#!/usr/bin/env bash
# Renders store screenshots from src/shots.html with headless Chrome.
#   play/  1080 x 1920  (Google Play phone, 9:16)
#   ios/   1290 x 2796  (App Store 6.7"/6.9" display)
set -euo pipefail
cd "$(dirname "$0")"
CHROME="${CHROME:-/c/Program Files/Google/Chrome/Application/chrome.exe}"
SRC="file:///$(cd src && pwd -W)/shots.html"
render() { # dir w h
  mkdir -p "screenshots/$1"
  for s in 1 2 3 4 5 6; do
    out="$(cd "screenshots/$1" && pwd -W)/0${s}.png"
    "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
      --allow-file-access-from-files --virtual-time-budget=3000 \
      --window-size="$2,$3" --screenshot="$out" "$SRC?s=$s" >/dev/null 2>&1
    echo "screenshots/$1/0${s}.png"
  done
}
render play 1080 1920
render ios 1290 2796
