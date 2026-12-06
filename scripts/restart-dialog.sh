#!/bin/bash
# Fragt per zenity nach und startet den Client dann neu.
export DISPLAY="${DISPLAY:-:0}"

exec 9>"${XDG_RUNTIME_DIR:-/tmp}/scorer-restart.lock"
flock -n 9 || exit 0

if zenity --question --title="Neustart" \
          --text="Client jetzt neu starten?" \
          --ok-label="Neu starten" --cancel-label="Abbrechen" \
          --width=350 --timeout=30; then
    systemctl reboot
fi
