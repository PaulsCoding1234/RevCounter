#!/bin/sh
# Checks the full-screen Ghibli's electronics and drive modes with scripted drives.
cd "$(dirname "$0")/.." || exit 1
OUT=$(mktemp -d)
swiftc -O RevCounter/Simulation/*.swift Tools/ClusterTest/main.swift -o "$OUT/clustertest" && "$OUT/clustertest" "$@"
