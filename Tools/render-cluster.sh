#!/bin/sh
# Renders the full-screen cluster to a PNG: render-cluster.sh out.png width [night] [lights] [sport] [drive] [page n] [view n] [fault name]
cd "$(dirname "$0")/.." || exit 1
OUT=${CLUSTER_BUILD:-$(mktemp -d)}
[ -x "$OUT/render" ] || swiftc -O RevCounter/Simulation/*.swift RevCounter/Views/DialArt.swift RevCounter/Views/GhibliDialView.swift \
  RevCounter/Views/ClusterView.swift RevCounter/Views/CentreScreen.swift Tools/RenderCluster/main.swift -o "$OUT/render" || exit 1
"$OUT/render" "$@"
