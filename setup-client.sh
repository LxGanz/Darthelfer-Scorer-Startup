#!/bin/bash
# Richtet einen Lubuntu/Ubuntu-Client für das Scorer-Setup ein:
#   - installiert fehlende Pakete
#   - ersetzt Snap-Firefox durch das Mozilla-.deb
#   - legt die Python-Umgebung an
#   - richtet Tastenkürzel (Herunterfahren, Neustart, Firefox beenden, Startscript) ein
#   - legt den Autostart an
# Aufruf als normaler Benutzer (nicht mit sudo):  bash setup-client.sh [-y]
#   -y / --yes   Rückfragen automatisch mit "ja" beantworten
# Kürzel und Optionen stehen in config.env; clientspezifisches in config.local.env.
set -u

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
YES=0
for arg in "$@"; do
    case "$arg" in
        -y|--yes) YES=1 ;;
        -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
        *) echo "Unbekannte Option: $arg" >&2; exit 1 ;;
    esac
done

log()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '  \033[32mOK\033[0m  %s\n' "$*"; }
warn() { printf '  \033[33m!\033[0m   %s\n' "$*" >&2; }
die()  { printf '\n\033[31mFEHLER:\033[0m %s\n' "$*" >&2; exit 1; }
confirm() {
    [ "$YES" = "1" ] && return 0
    local a
    read -r -p "$1 [j/N] " a
    [[ "$a" =~ ^[jJyY]$ ]]
}

# --- Konfiguration laden (mit Standardwerten für ältere config.env) ---
# shellcheck source=config.env
source "$DIR/config.env"
[ -f "$DIR/config.local.env" ] && source "$DIR/config.local.env"
: "${SHORTCUT_SHUTDOWN=KP_Divide}"
: "${SHORTCUT_RESTART=KP_Multiply}"
: "${SHORTCUT_CLOSE_FIREFOX=KP_Subtract}"
: "${SHORTCUT_STARTUP=KP_Add}"
: "${AUTOSTART=1}"
: "${FIREFOX_L10N=de}"

# --- Vorprüfungen ---
[ "$(id -u)" -ne 0 ] || die "Bitte nicht als root und nicht mit sudo starten. Das Script fragt bei Bedarf selbst nach dem sudo-Passwort."
command -v apt-get >/dev/null 2>&1 || die "Dieses Script unterstützt nur Debian/Ubuntu/Lubuntu (apt)."
command -v sudo >/dev/null 2>&1 || die "sudo ist nicht installiert."
sudo -v || die "Kein sudo-Zugriff."
if [ "${XDG_SESSION_TYPE:-}" = "wayland" ]; then
    warn "Wayland-Sitzung erkannt: Das Scorer-Setup (xinput/X11) und die Tastenkürzel brauchen eine X11-Sitzung."
fi

# --- 1. Pakete ---
log "Pakete prüfen"
PACKAGES=(wget ca-certificates git zenity xbindkeys x11-xserver-utils x11-utils xinput python3 python3-venv)
missing=()
for p in "${PACKAGES[@]}"; do
    dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q "install ok installed" || missing+=("$p")
done
if [ ${#missing[@]} -gt 0 ]; then
    echo "  Fehlend: ${missing[*]}"
    sudo apt-get update && sudo apt-get install -y "${missing[@]}" || die "Paketinstallation fehlgeschlagen."
else
    ok "Alle benötigten Pakete sind installiert."
fi

# --- 2. Firefox (Mozilla-.deb statt Snap) ---
log "Firefox prüfen"
firefox_snap_installed() {
    if command -v snap >/dev/null 2>&1 && snap list firefox >/dev/null 2>&1; then
        return 0
    fi
    local v
    v=$(dpkg-query -W -f='${Version}' firefox 2>/dev/null || true)
    [[ "$v" == *snap* ]]
}

if firefox_snap_installed; then
    warn "Firefox ist als Snap (oder als Snap-Übergangspaket) installiert."
    confirm "Snap-Firefox jetzt entfernen? Daten des Snap-Profils gehen verloren." || die "Abgebrochen."
    pkill -x firefox 2>/dev/null; sleep 1
    if command -v snap >/dev/null 2>&1 && snap list firefox >/dev/null 2>&1; then
        sudo snap remove --purge firefox || die "Snap-Firefox konnte nicht entfernt werden."
    fi
    if dpkg-query -W -f='${Status}' firefox 2>/dev/null | grep -q "install ok installed"; then
        sudo apt-get remove -y firefox || die "Firefox-Übergangspaket konnte nicht entfernt werden."
    fi
    ok "Snap-Firefox entfernt."
fi

# Mozilla-APT-Repository einrichten (nur wenn noch nicht vorhanden)
MOZ_KEY=/etc/apt/keyrings/packages.mozilla.org.asc
sudo install -d -m 0755 /etc/apt/keyrings
if ! grep -rqs "packages.mozilla.org" /etc/apt/sources.list /etc/apt/sources.list.d/ 2>/dev/null; then
    [ -s "$MOZ_KEY" ] || wget -q https://packages.mozilla.org/apt/repo-signing-key.gpg -O- | sudo tee "$MOZ_KEY" >/dev/null
    echo "deb [signed-by=$MOZ_KEY] https://packages.mozilla.org/apt mozilla main" | sudo tee /etc/apt/sources.list.d/mozilla.list >/dev/null
    ok "Mozilla-Repository eingetragen."
else
    ok "Mozilla-Repository bereits vorhanden."
fi
# Priorität setzen, damit Ubuntu nicht wieder das Snap-Übergangspaket einspielt
printf '\nPackage: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n\nPackage: firefox*\nPin: release o=Ubuntu\nPin-Priority: -1\n' \
    | sudo tee /etc/apt/preferences.d/mozilla >/dev/null

sudo apt-get update || warn "apt-get update meldete Fehler."
if dpkg-query -W -f='${Status}' firefox 2>/dev/null | grep -q "install ok installed"; then
    ok "Firefox ist bereits als .deb installiert, prüfe auf Updates."
fi
sudo apt-get install -y firefox || die "Firefox-Installation fehlgeschlagen."
if [ -n "$FIREFOX_L10N" ]; then
    sudo apt-get install -y "firefox-l10n-$FIREFOX_L10N" || warn "Sprachpaket firefox-l10n-$FIREFOX_L10N nicht installiert."
fi
firefox_snap_installed && die "Firefox ist weiterhin die Snap-Version. Bitte Ausgabe von 'apt-cache policy firefox' prüfen."
ok "$(firefox --version 2>/dev/null || echo 'Firefox installiert')"

# --- 3. Python-Umgebung ---
log "Python-Umgebung einrichten"
chmod +x "$DIR/startup.sh" "$DIR/scorer_launcher.py" "$DIR/setup-client.sh" "$DIR"/scripts/*.sh
[ -x "$DIR/.venv/bin/python" ] || python3 -m venv "$DIR/.venv" || die "venv konnte nicht angelegt werden."
"$DIR/.venv/bin/pip" install -q -r "$DIR/requirements.txt" || die "pip install fehlgeschlagen."
ok "Selenium installiert (.venv)."

# --- 4. Lokale Konfiguration ---
log "Lokale Konfiguration prüfen"
if [ ! -f "$DIR/config.local.env" ]; then
    {
        echo "# Werte nur für diesen Client (überschreiben config.env). Nicht im Git."
        echo "#TOUCH_OUTPUT=\"HDMI-2\""
        echo "#TOUCH_NAME=\"wch.cn TouchScreen\""
        echo "#SHORTCUT_SHUTDOWN=\"KP_Divide\""
        if [ -n "${DISPLAY:-}" ]; then
            echo "#"
            echo "# Erkannte Monitore:"
            xrandr --query 2>/dev/null | awk '$2=="connected"{print "#   " $1}'
            echo "# Erkannte Eingabegeräte (Touchscreen?):"
            xinput list --name-only 2>/dev/null | sed 's/^/#   /'
        fi
    } > "$DIR/config.local.env"
    ok "config.local.env angelegt (Beispielwerte auskommentiert)."
else
    ok "config.local.env vorhanden."
fi

# --- 5. Tastenkürzel (xbindkeys) ---
log "Tastenkürzel einrichten"
RC_DIR="$HOME/.config/scorer-startup"
RC="$RC_DIR/xbindkeysrc"
mkdir -p "$RC_DIR"
declare -A USED=()

add_binding() {
    local spec="${1// /}" cmd="$2" label="$3" mods key
    if [ -z "$spec" ]; then
        warn "$label: kein Kürzel konfiguriert, übersprungen."
        return
    fi
    if [ -n "${USED[$spec]:-}" ]; then
        warn "$label: Kürzel '$spec' wird schon für '${USED[$spec]}' verwendet, übersprungen."
        return
    fi
    USED[$spec]="$label"
    printf '  %-18s -> %s\n' "$label" "$spec" >&2
    if [[ "$spec" == *+* ]]; then
        mods="${spec%+*}"
        key="${spec##*+}"
        spec="$mods + $key"
    fi
    echo "# $label"
    echo "\"'$cmd'\""
    echo "  $spec"
    echo
}

{
    echo "# Automatisch von setup-client.sh erzeugt. Kürzel in config(.local).env ändern und das Script erneut starten."
    echo
    add_binding "$SHORTCUT_SHUTDOWN"      "$DIR/scripts/shutdown-dialog.sh" "Herunterfahren"
    add_binding "$SHORTCUT_RESTART"       "$DIR/scripts/restart-dialog.sh"  "Neustart"
    add_binding "$SHORTCUT_CLOSE_FIREFOX" "$DIR/scripts/close-firefox.sh"   "Firefox beenden"
    add_binding "$SHORTCUT_STARTUP"       "$DIR/scripts/start-setup.sh"     "Scorer-Setup starten"
} > "$RC"
ok "Kürzel-Datei: $RC"

# --- 6. Autostart ---
log "Autostart einrichten"
AUTOSTART_DIR="$HOME/.config/autostart"
mkdir -p "$AUTOSTART_DIR"
cat > "$AUTOSTART_DIR/scorer-xbindkeys.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Scorer Tastenkürzel
Exec=xbindkeys -f "$RC"
DESK
ok "Tastenkürzel starten mit der Sitzung."
if [ "$AUTOSTART" = "1" ]; then
    cat > "$AUTOSTART_DIR/scorer-startup.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Scorer Startup
Exec="$DIR/scripts/start-setup.sh"
DESK
    ok "Scorer-Setup startet mit der Sitzung (AUTOSTART=0 in config.local.env schaltet das ab)."
else
    rm -f "$AUTOSTART_DIR/scorer-startup.desktop"
    ok "Autostart des Scorer-Setups ist deaktiviert."
fi

# --- 7. Tastenkürzel sofort aktivieren ---
if [ -n "${DISPLAY:-}" ] && [ "${XDG_SESSION_TYPE:-x11}" != "wayland" ]; then
    pkill -x xbindkeys 2>/dev/null
    if xbindkeys -f "$RC"; then
        ok "Tastenkürzel sind jetzt aktiv."
    else
        warn "xbindkeys konnte nicht gestartet werden (Kürzel-Datei prüfen)."
    fi
else
    warn "Keine grafische X11-Sitzung: Die Kürzel werden erst nach der nächsten Anmeldung aktiv."
fi

log "Fertig."
echo "  Test: Kürzel für 'Scorer-Setup starten' drücken oder $DIR/startup.sh ausführen."
echo "  Log des Setups: ~/.cache/scorer-startup.log"
