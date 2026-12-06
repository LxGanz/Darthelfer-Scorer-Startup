#!/bin/bash
# Startet startup.sh (Firefox-Setup) und schreibt die Ausgabe in ein Logfile.
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$HOME/.cache"
exec "$DIR/startup.sh" >> "$HOME/.cache/scorer-startup.log" 2>&1
