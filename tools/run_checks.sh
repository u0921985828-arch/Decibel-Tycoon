#!/usr/bin/env bash
# Comprobaciones del proyecto. Respalda y restaura tu partida guardada.
# Uso: tools/run_checks.sh   (necesita `godot` 4.3 en el PATH; sale con código ≠ 0 si algo falla)
set -u
cd "$(dirname "$0")/.."
SAVE="${HOME}/.local/share/godot/app_userdata/DeciBel Tycoon"
TMP="$(mktemp -d)"; mkdir -p "$SAVE"
cp -a "$SAVE/." "$TMP/" 2>/dev/null
restore() { rm -f "$SAVE"/decibel_tycoon_save.json*; cp -a "$TMP/." "$SAVE/" 2>/dev/null; rm -rf "$TMP"; }
trap restore EXIT
fail=0
G="godot --headless --path ."
$G --import >/dev/null 2>&1
out=$(timeout 120 $G --quit-after 60 2>&1 | grep -vE "ALSA|audio|Godot Engine|Parameter \"m\"|mesh_get_surface|leaked|cleanup|ObjectDB")
[ -z "$out" ] && echo "OK   compila sin errores" || { echo "FAIL compilación:"; echo "$out" | head; fail=1; }
timeout 300 $G --script res://tools/check_footprints.gd 2>&1 | grep -q "FOOT_DONE bad=0" && echo "OK   huellas de colocación" || { echo "FAIL huellas"; fail=1; }
timeout 120 $G --script res://tools/check_save.gd 2>&1 | grep -q "SAVE_DONE bad=0" && echo "OK   guardado" || { echo "FAIL guardado"; fail=1; }
if command -v xvfb-run >/dev/null; then
  timeout 400 xvfb-run -a -s "-screen 0 1280x720x24" godot --display-driver x11 --rendering-driver opengl3 --path . --script res://tools/check_collisions.gd 2>&1 | grep -q "COLL_DONE bad=0" && echo "OK   colisiones (jugador, aparatos, manos y dedos)" || { echo "FAIL colisiones"; fail=1; }
else echo "SKIP colisiones (falta xvfb-run)"; fi
res=$(timeout 900 $G --script res://tools/soak.gd -- 0 1 1 2 2>&1 | grep "^TUNE")
f8=$(echo "$res" | sed -n 's/.*"f8": \([0-9.]*\).*/\1/p')
if [ -n "$f8" ] && awk "BEGIN{exit !($f8 >= 12 && $f8 <= 30)}"; then echo "OK   economía: fase 8 a las ${f8} h (2 giros/s; objetivo 12–30 h)"; else echo "FAIL economía: f8=${f8:-?} h fuera de 12–30 h"; fail=1; fi
exit $fail
