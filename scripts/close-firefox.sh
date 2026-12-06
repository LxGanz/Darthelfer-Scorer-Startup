#!/bin/bash
# Beendet alle laufenden Firefox-Fenster: erst freundlich (SIGTERM), nach 10 s mit Gewalt.

running() { pgrep -x firefox >/dev/null || pgrep -x firefox-bin >/dev/null; }

running || exit 0
pkill -TERM -x firefox 2>/dev/null
pkill -TERM -x firefox-bin 2>/dev/null

for _ in $(seq 1 20); do
    running || exit 0
    sleep 0.5
done

pkill -KILL -x firefox 2>/dev/null
pkill -KILL -x firefox-bin 2>/dev/null
exit 0
