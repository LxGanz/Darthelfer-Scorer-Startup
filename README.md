# Scorer-Startscript

Startet auf einem Linux-Rechner (X11) die Dart-Scorer-Seite <https://scorer.darthelfer.de/>:

1. Touchscreen einrichten (dem richtigen Monitor zuordnen, optional um 180° gedreht)
2. Firefox mit der Seite auf dem Touch-Monitor öffnen
3. Sich kurz an Firefox andocken und den Knopf auf der Seite klicken (per Beschriftung oder CSS-Selektor, **nicht** per Pixelposition)
4. Das dadurch geöffnete zweite Fenster auf den anderen Monitor verschieben und in den Vollbildmodus schalten

## Client automatisch einrichten (Lubuntu/Ubuntu)

```bash
sudo apt install git
git clone https://github.com/LxGanz/Darthelfer-Scorer-Startup.git ~/scorer-startup
cd ~/scorer-startup
bash setup-client.sh
```

Das Script (als normaler Benutzer starten, nicht mit `sudo`):

1. prüft und installiert fehlende Pakete,
2. entfernt Snap-Firefox, falls vorhanden, und installiert das .deb von Mozilla,
3. legt die Python-Umgebung an,
4. richtet Tastenkürzel ein und trägt den Autostart ein.

Standardkürzel (Nummernblock, unabhängig vom NumLock): `KP_Divide` Herunterfahren, `KP_Multiply` Neustart (beide mit zenity-Rückfrage),
`KP_Subtract` alle Firefox-Fenster beenden, `KP_Add` Scorer-Setup neu starten.
Andere Kürzel pro Client in `config.local.env` setzen (z. B. `SHORTCUT_SHUTDOWN="Control+Alt+q"`) und `bash setup-client.sh` erneut starten.
Den Namen einer Taste zeigt `xbindkeys --key`. Das Log des Setups liegt in `~/.cache/scorer-startup.log`.

## Manuelle Installation

```bash
sudo apt install xdotool x11-xserver-utils x11-utils xinput python3-venv
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
```

Selenium lädt den passenden `geckodriver` beim ersten Start selbst herunter (Internet nötig).
Alternativ `geckodriver` manuell installieren und in den `PATH` legen.

> **Hinweis Ubuntu:** Die Snap-Version von Firefox arbeitet schlecht mit `geckodriver` zusammen.
> Wenn Firefox nicht startet, die .deb-Version von Mozilla verwenden.

## Einrichtung

1. `config.env` prüfen: Monitornamen (`xrandr`), Touchscreen-Name (`xinput list`).
2. Knopf finden: `BUTTON_TEXT` und `BUTTON_SELECTOR` leer lassen und `./startup.sh` starten.
   Das Script listet alle klickbaren Elemente der Seite auf. Die passende Beschriftung
   dann bei `BUTTON_TEXT` eintragen (oder per Entwicklerwerkzeuge einen CSS-Selektor bei `BUTTON_SELECTOR`).
3. Erneut starten.

Eigene Anpassungen, die nicht ins Git sollen, in `config.local.env` ablegen (überschreibt `config.env`).

## Autostart

Beispiel `~/.config/autostart/scorer.desktop`:

```ini
[Desktop Entry]
Type=Application
Name=Scorer
Exec=/pfad/zu/scorer-startup/startup.sh
```

## Hinweise

- Das Script startet Firefox selbstständig, dockt sich kurz an (Marionette, Port 2828), erledigt Klick und Fensterverschiebung und beendet sich dann. Firefox läuft weiter.
- Schließt sich Firefox beim Ende des Scripts trotzdem mit, in `config.env` `KEEP_RUNNING=1` setzen. Dann bleibt das Script laufen, solange Firefox offen ist.
- `TOUCH_ROTATE_180`: Ist die Berührung nach dem Start seitenverkehrt, den Wert in `config.env` umstellen (1 ↔ 0).
- Das alte Script liegt zum Vergleich in `legacy/`.
