#!/bin/sh
# Renders the rev counter to a PNG: render-dial.sh out.png side rpm [icon]
cd "$(dirname "$0")/.." || exit 1
OUT=$(mktemp -d)
swiftc -O RevCounter/Simulation/Engine.swift RevCounter/Views/DialArt.swift RevCounter/Views/RevCounterView.swift \
  Tools/RenderDial/main.swift -o "$OUT/render" && "$OUT/render" "$@"
