#!/bin/sh
# Juega las seis partidas de prueba en paralelo. Uso: sh juego/pruebas/todas.sh
cd "$(dirname "$0")/.." || exit 1
S=$(mktemp -d); r=0
for m in bueno malo dia prision andar calle; do
  ( timeout 300 godot --headless --fixed-fps 30 --path . pruebas/partida.tscn -- $m > "$S/$m.log" 2>&1 ) &
done
wait
for m in bueno malo dia prision andar calle; do
  grep RESULTADO "$S/$m.log" || { echo "RESULTADO $m SIN TERMINAR"; tail -3 "$S/$m.log"; }
  grep -q "RESULTADO $m OK" "$S/$m.log" || r=1
  # los avisos de RID al cerrar en modo headless no cuentan
  sed -i "/RID allocations/d" "$S/$m.log"
  if grep -q "ERROR" "$S/$m.log"; then r=1; grep -A2 ERROR "$S/$m.log" | sort | uniq -c | sort -rn | head -12; fi
done
for m in toques reglas; do
  timeout 100 godot --headless --fixed-fps 60 --path . pruebas/$m.tscn > "$S/$m.log" 2>&1 || r=1
  grep -E "RESULTADO|  FALLO|SCRIPT ERROR" -A1 "$S/$m.log" || r=1
done
echo "registros en $S"; exit $r
