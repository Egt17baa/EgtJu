#!/bin/sh
# Lanza todas las pruebas en paralelo. Uso: [HILOS=2] [GODOT=ruta] [REGISTROS=carpeta] sh juego/pruebas/todas.sh [prueba...]
# Sin HILOS: una por procesador, mientras queden 1,2 GB libres para cada una.
# Devuelve 0 solo si todas han terminado, han dicho que están bien y no han dejado errores.
cd "$(dirname "$0")/.." || exit 1
S=${REGISTROS:-$(mktemp -d)}; mkdir -p "$S"; S=$(cd "$S" && pwd); GODOT=${GODOT:-godot}; export S GODOT
if [ -z "$HILOS" ]; then
  HILOS=$(nproc); m=$(awk '/^MemAvailable/{print int($2/1200000)}' /proc/meminfo 2>/dev/null)
  [ -n "$m" ] && [ "$m" -lt "$HILOS" ] && HILOS=$m
fi
[ "$HILOS" -ge 1 ] 2>/dev/null || HILOS=1
P=${*:-modulos servicios1 servicios2 servicios3 servicios4 servicios5 servicios6 servicios7 servicios8 servicios9 bueno andar calle malo dia prision toques menus pantallas vida vecinos reglas puente carcel embestida vecindario historias gv_detener gv_seguir gv_soltar velada variedad sucesos agua barcos comercios azoteas campo pelea nocturnas rescate bronca senderista yate laguna caidas desplomes caidas_muchas caida_noche peso ascensor cambio finales ladron_playa contrabando tejado busqueda empujon arena salto escaleras perdidas despenado posadas tirarse flota aeropuerto avioneta helicoptero avion linea mapa objetos aereo fugitivo aeroclub enc_pasaporte enc_maleta enc_embarque enc_pista enc_socorro enc_toallas enc_tesoro enc_averia enc_deriva enc_cepos enc_fogatas enc_musico enc_silencio enc_desahucio enc_impago enc_billetes enc_cadena caza_puente caza_corredor caza_cascada caza_megafonia caza_taxi terminal panoramico radio_coche hablan hablan_noche tropiezos}
printf '%s\n' $P | xargs -P "$HILOS" -I{} sh -c '
  case {} in modulos|toques|menus|pantallas|reglas|vida|vecinos|finales|carcel) e={}; f=60;; puente|embestida|vecindario|historias|gv_detener|gv_seguir|gv_soltar|velada|variedad|sucesos|agua|barcos|comercios|azoteas|campo|pelea|nocturnas|rescate|bronca|senderista|yate|laguna|caidas|desplomes|caidas_muchas|caida_noche|peso|ascensor|ladron_playa|contrabando|tejado|busqueda|empujon|arena|salto|escaleras|perdidas|despenado|posadas|tirarse|flota|aeropuerto|avioneta|helicoptero|avion|linea|mapa|objetos|aereo|fugitivo|aeroclub|enc_*|caza_*|terminal|panoramico|radio_coche|hablan|hablan_noche|tropiezos) e=mundo; f=60;; *) e=partida; f=30;; esac
  T=300; [ {} = calle ] && T=1500
  # cada una con su carpeta de datos: «finales» guarda de verdad
  D=$(mktemp -d); t=$(date +%s); rm -f "$S/{}.fin"
  XDG_DATA_HOME=$D timeout $T "$GODOT" --headless --fixed-fps $f --path . pruebas/$e.tscn -- {} > "$S/{}.log" 2>&1; echo $? > "$S/{}.fin"
  rm -rf "$D"; echo $(($(date +%s) - t)) > "$S/{}.seg"'
bien=0; mal=""
for m in $P; do
  L="$S/$m.log"; ok=1; fin=$(cat "$S/$m.fin" 2>/dev/null)
  grep -E "RESULTADO|  FALLO|  SIN VOZ" "$L" || { ok=0; echo "RESULTADO $m SIN TERMINAR"; tail -3 "$L"; }
  [ "$fin" = 124 ] && echo "  $m: se ha pasado de tiempo"
  [ "$fin" = 0 ] || ok=0
  # no cuentan los avisos de RID y recursos al cerrar en modo headless, ni los modelos rotos que «modulos» carga a propósito
  N="RID allocations|resources still in use at exit"; [ "$m" = modulos ] && N="$N|Failed to load model: .*roto_"
  if grep -vE "$N" "$L" | grep -q "ERROR"; then ok=0; grep -vE "$N" "$L" | grep -A2 ERROR | sort | uniq -c | sort -rn | head -12; fi
  if [ $ok = 1 ]; then bien=$((bien + 1)); else mal="$mal $m"; fi
done
echo "TOTAL $bien bien de $(echo $P | wc -w), $HILOS a la vez${mal:+; con fallos:$mal}"
echo "las más lentas: $(for m in $P; do echo "$(cat "$S/$m.seg") $m"; done | sort -rn | head -5 | awk '{printf "%s %ss  ", $2, $1}')"
echo "registros en $S"; [ -z "$mal" ]
