#!/bin/sh
# Lanza todas las pruebas en paralelo, tantas a la vez como procesadores. Uso: sh juego/pruebas/todas.sh [prueba...]
cd "$(dirname "$0")/.." || exit 1
S=$(mktemp -d); r=0; export S
P=${*:-servicios1 servicios2 bueno andar calle malo dia prision toques reglas}
printf '%s\n' $P | xargs -P "$(nproc)" -I{} sh -c '
  case {} in toques|reglas) e={}; f=60;; *) e=partida; f=30;; esac
  timeout 300 godot --headless --fixed-fps $f --path . pruebas/$e.tscn -- {} > "$S/{}.log" 2>&1; echo $? > "$S/{}.fin"'
for m in $P; do
  L="$S/$m.log"
  grep -E "RESULTADO|  FALLO|  SIN VOZ" "$L" || { echo "RESULTADO $m SIN TERMINAR"; tail -3 "$L"; }
  [ "$(cat "$S/$m.fin")" = 0 ] || r=1
  # los avisos de RID al cerrar en modo headless no cuentan
  if grep -v "RID allocations" "$L" | grep -q "ERROR"; then r=1; grep -v "RID allocations" "$L" | grep -A2 ERROR | sort | uniq -c | sort -rn | head -12; fi
done
echo "registros en $S"; exit $r
