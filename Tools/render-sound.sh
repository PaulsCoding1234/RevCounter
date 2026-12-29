#!/bin/sh
# Renders a scripted drive through the V8 synth: render-sound.sh out.wav out.png
cd "$(dirname "$0")/.." || exit 1
OUT=$(mktemp -d)
swiftc -O RevCounter/Simulation/*.swift RevCounter/Audio/V8Synth.swift \
  Tools/SoundTest/main.swift -o "$OUT/soundtest" && "$OUT/soundtest" "$1" "$2"
