#!/bin/sh
# Renders a scripted drive through the synth: render-sound.sh out.wav out.png [classicV8|ghibliSQ4 [chime] [comfort|sport|ice] [cues]]
cd "$(dirname "$0")/.." || exit 1
OUT=$(mktemp -d)
swiftc -O RevCounter/Simulation/*.swift RevCounter/Audio/EngineSynth.swift RevCounter/Audio/EngineVoice.swift RevCounter/Audio/Chime.swift RevCounter/Audio/ClusterSounds.swift \
  Tools/SoundTest/main.swift -o "$OUT/soundtest" && "$OUT/soundtest" "$@"
