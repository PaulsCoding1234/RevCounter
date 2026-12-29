#!/bin/sh
# Checks the Ghibli touchscreen: radio, player, climate, phone, navigation, memory and 160,000 random presses.
cd "$(dirname "$0")/.." || exit 1
OUT=$(mktemp -d)
swiftc -O RevCounter/Simulation/*.swift Tools/HeadUnitTest/main.swift -o "$OUT/headunittest" && "$OUT/headunittest"
