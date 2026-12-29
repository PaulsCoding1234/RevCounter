#!/bin/sh
# Renders pages of the Ghibli touchscreen to one PNG: render-head-unit.sh out.png columns [en|de] [night] radio climate nav …
cd "$(dirname "$0")/.." || exit 1
OUT=${HEAD_UNIT_BUILD:-$(mktemp -d)}
[ -x "$OUT/render" ] || swiftc -O RevCounter/Simulation/*.swift RevCounter/Views/DialArt.swift RevCounter/Views/GhibliDialView.swift \
  RevCounter/Views/Touch*.swift RevCounter/Views/NavPages.swift RevCounter/Views/TileIcon.swift RevCounter/Views/MapCanvas.swift Tools/RenderHeadUnit/main.swift -o "$OUT/render" || exit 1
"$OUT/render" "$@"
