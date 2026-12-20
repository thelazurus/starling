#!/usr/bin/env bash
# Draws the small logo at the bottom of the boot screen -> ../build/boot/watermark.png
# Needs ImageMagick with librsvg, and the Quicksand font (SIL Open Font License).   usage: watermark.sh <Quicksand-Bold.ttf>
set -euo pipefail
font=${1:?where is Quicksand-Bold.ttf?}; cd "$(dirname "$0")"
magick \( -background none -density 600 mark-simple.svg -trim +repage -resize x40 \) \
  \( -density 72 -background none -fill '#f4f4f6' -font "$font" -pointsize 34 label:starling -trim +repage \) \
  -background none -gravity center +smush 12 -bordercolor none -border 2 -strip "${OUT:-../build/boot/watermark.png}"
