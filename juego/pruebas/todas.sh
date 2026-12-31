#!/bin/sh
# Juega las cuatro partidas de prueba en paralelo. Uso: sh juego/pruebas/todas.sh
cd "$(dirname "$0")/.." || exit 1
S=$(mktemp -d); r=0
for m in bueno malo dia prision; do
  ( timeout 240 godot --headless --fixed-fps 30 --path . pruebas/partida.tscn -- $m > "$S/$m.log" 2>&1 ) &
done
wait
for m in bueno malo dia prision; do
  grep RESULTADO "$S/$m.log" || { echo "RESULTADO $m SIN TERMINAR"; tail -3 "$S/$m.log"; }
  grep -q "RESULTADO $m OK" "$S/$m.log" || r=1
  if grep -q "ERROR" "$S/$m.log"; then r=1; grep -A2 ERROR "$S/$m.log" | sort | uniq -c | sort -rn | head -12; fi
done
echo "registros en $S"; exit $r
