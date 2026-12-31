#!/usr/bin/env bash
# The Android app's buttons on the screen, for many screen sizes, sideways and upright. A few seconds, no phone, no ticket.
#   bash scripts/check_pad_layout.sh [WIDTHxHEIGHT OUT.png ...]        LOOK at the pictures.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
. "$HOME/android/env.sh"
javac -d "$T" "$ROOT/android/app/src/main/java/recomp/host/PadLayout.java" "$ROOT/tests/PadLayoutTest.java"
java -Djava.awt.headless=true -cp "$T" recomp.host.PadLayoutTest "$@"
