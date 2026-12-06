#!/bin/bash
# Fragt per zenity nach und fährt den Client dann herunter.
export DISPLAY="${DISPLAY:-:0}"

# Mehrfaches Drücken des Kürzels soll nicht mehrere Dialoge öffnen
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/scorer-shutdown.lock"
flock -n 9 || exit 0

if zenity --question --title="Herunterfahren" \
          --text="Client jetzt herunterfahren?" \
          --ok-label="Herunterfahren" --cancel-label="Abbrechen" \
          --width=350 --timeout=30; then
    systemctl poweroff
fi
