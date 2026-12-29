#!/bin/sh
# Builds the simulation for the Mac and runs scripted test drives.
cd "$(dirname "$0")/.." || exit 1
OUT=$(mktemp -d)
swiftc -O RevCounter/Simulation/Engine.swift RevCounter/Simulation/Transmission.swift \
  RevCounter/Simulation/Drivetrain.swift Tools/SimTest/main.swift -o "$OUT/simtest" && "$OUT/simtest"
