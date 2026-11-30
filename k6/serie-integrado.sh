#!/usr/bin/env bash
# Serie completa de carga (50/100/500/1000 VUs) contra el entorno integrado de despliegue/ y su tabla de resultados.
# Se corre UNA vez, en el servidor, desde la raíz del repo:
#
#   ./k6/serie-integrado.sh
#
# Por cada escalón: (1) deja el stack en estado conocido, (2) corre k6 con ./k6/correr.sh, (3) mide CPU y memoria de cada
# contenedor y del servidor en paralelo, (4) guarda consola + resumen JSON, (5) regenera resultados/integrado/comparativa.md.
# Los números salen de los archivos de k6, `docker stats` y `vmstat`: nada se anota a mano.
#
# Variables (todas opcionales):
#   GRUPOS="grupo5"              grupo5, grupo12 o "grupo5 grupo12" (secuenciales, cada uno con toda la serie)
#   VUS_LIST="50 100 500 1000"   escalones, en orden. Probar primero:  VUS_LIST="2" RAMPA=5s DURACION=15s ./k6/serie-integrado.sh
#   RAMPA=1m DURACION=3m         tiempos oficiales de la consigna
#   MAX_ERR=20                   si un escalón supera este % de errores la serie se corta (protege al servidor)
#   RESET=restart|limpio|no      restart (def.): reinicia contenedores, conserva datos. limpio: borra volúmenes y recrea TODO
#                                (se pierden los datos de todos los módulos). no: no toca nada.
#   ENFRIAR=60                   segundos de pausa entre escalones
#   CONFIRMAR=1                  en vez de la pausa fija, espera tu Enter entre escalones (tiempo para sacar capturas)
#   YES=1                        no pedir confirmación en RESET=limpio
set -uo pipefail

# Necesita Docker: si el usuario no está en el grupo docker, se relanza con sudo conservando el entorno.
if ! docker info >/dev/null 2>&1; then exec sudo -E "$0" "$@"; fi
command -v python3 >/dev/null || { echo "Falta python3 (sudo apt install -y python3)"; exit 1; }

AQUI="$(cd "$(dirname "$0")" && pwd)"
RAIZ="$(cd "$AQUI/.." && pwd)"
DESP="$RAIZ/despliegue"
[ -f "$DESP/.env" ] || { echo "No existe $DESP/.env (copiá .env.example y completalo)"; exit 1; }

VUS_LIST="${VUS_LIST:-50 100 500 1000}"
RAMPA="${RAMPA:-1m}"; DURACION="${DURACION:-3m}"
MAX_ERR="${MAX_ERR:-20}"; RESET="${RESET:-restart}"; ENFRIAR="${ENFRIAR:-60}"
GRUPOS="${GRUPOS:-grupo5}"   # grupo5, grupo12 o ambos (en orden, uno despues del otro)
SERIE="$(date +%Y%m%d-%H%M%S)"
DEST="$RAIZ/resultados/integrado/serie-$SERIE"
mkdir -p "$DEST"
FILAS="$DEST/filas.jsonl"; : > "$FILAS"
ENTORNO="$DEST/entorno.txt"

dc() { docker compose -f "$DESP/docker-compose.yml" --env-file "$DESP/.env" "$@"; }
JWT_SECRETO="$(grep '^JWT_SECRETO_M6=' "$DESP/.env" | cut -d= -f2-)"
export JWT_SECRETO RAMPA DURACION
PIDS=()
limpiar() { for p in "${PIDS[@]:-}"; do [ -n "$p" ] && kill "$p" 2>/dev/null; done; PIDS=(); }
trap 'limpiar; echo; echo "Serie interrumpida. Lo ya medido quedó en $DEST"; exit 130' INT TERM

a_seg() { case "$1" in *m) echo $(( ${1%m} * 60 ));; *s) echo "${1%s}";; *) echo "$1";; esac; }
hora() { date '+%H:%M:%S'; }
aviso() { printf '\a\n######## [%s] %s ########\n' "$(hora)" "$1" >&2; }
# Avisos con hora durante la carga: cuándo está en régimen (momento de las capturas) y cuándo queda poco.
avisar_capturas() { # $1=VUs
  local rampa dur t1 t2; rampa=$(a_seg "$RAMPA"); dur=$(a_seg "$DURACION")
  t1=$(( rampa + (dur > 60 ? 30 : dur / 2) ))
  sleep "$t1"; aviso "$1 VUs EN RÉGIMEN: TOMÁ LAS CAPTURAS AHORA (dashboard de Grafana + docker stats)"
  if [ "$dur" -gt 90 ]; then t2=$(( dur - 30 - (t1 - rampa) )); sleep "$t2"; aviso "$1 VUs: QUEDAN ~30 s de carga. Última chance para capturar"; fi
}

esperar() { # $1=nombre $2=url  (hasta 3 min)
  for _ in $(seq 1 90); do curl -sf -o /dev/null "$2" && return 0; sleep 2; done
  echo "!! $1 no responde en $2"; return 1
}
sano() { esperar "M6 G05" http://localhost:3000/health && esperar "M6 G12" http://localhost:3006/health && esperar "M8" http://localhost:3098/api/v1/health && esperar "Prometheus" http://localhost:9090/-/ready; }

# ---- entorno: queda guardado junto a los resultados
{
  echo "Fecha (UTC):     $(date -u '+%Y-%m-%d %H:%M:%S')"
  echo "Reloj sincroniz: $(timedatectl show -p NTPSynchronized --value 2>/dev/null || echo n/d)"
  echo "Servidor:        $(nproc) CPU, $(free -h | awk '/Mem:/{print $2}') RAM, $(uname -sr)"
  echo "Docker:          $(docker --version)"
  echo "Parámetros:      grupos=[$GRUPOS] escalones=[$VUS_LIST] rampa=$RAMPA régimen=$DURACION reset=$RESET corte>$MAX_ERR% errores"
  echo "Imágenes:"
  dc images 2>/dev/null | awk 'NR>1{printf "  %-22s %s:%s\n",$1,$2,$3}'
} > "$ENTORNO"
cat "$ENTORNO"; echo

echo ">> Chequeo inicial"; sano || { echo "El stack no está sano: levantalo con 'docker compose up -d' en despliegue/"; exit 1; }

reiniciar() {
  case "$RESET" in
    no) ;;
    restart)
      echo ">> Reinicio (conserva datos): bases, colas, M6, M8 y telemetría"
      dc restart postgres redis rabbitmq g12db m6 g12 m8 otel-collector jaeger loki prometheus >/dev/null; sleep 20 ;;
    limpio)
      if [ "${YES:-0}" != 1 ]; then
        read -r -p "RESET=limpio borra los datos de TODOS los módulos (volúmenes). ¿Seguir? [escribí SI] " r; [ "$r" = SI ] || exit 1
      fi
      echo ">> Reinicio LIMPIO: down -v + up -d (tarda un par de minutos)"
      dc down -v >/dev/null && dc up -d >/dev/null; sleep 30 ;;
    *) echo "RESET inválido: $RESET"; exit 2 ;;
  esac
  sano || { echo "!! El stack no volvió sano; se corta la serie."; exit 1; }
}

for GRUPO in $GRUPOS; do
for VU in $VUS_LIST; do
  echo; echo "================ $GRUPO · $VU VUs ================"
  reiniciar
  TS="$(date +%Y%m%d-%H%M%S)"
  CONSOLA="$DEST/consola-${VU}vu.txt"; STATS="$DEST/stats-${VU}vu.csv"; VMS="$DEST/vmstat-${VU}vu.txt"
  : > "$STATS"
  # Muestreo en paralelo: cada contenedor (docker stats) y el servidor entero (vmstat).
  ( i=0; while true; do i=$((i+1)); docker stats --no-stream --format "$i,{{.Name}},{{.CPUPerc}},{{.MemUsage}}" >> "$STATS"; sleep 1; done ) &
  PIDS+=($!)
  vmstat 2 > "$VMS" & PIDS+=($!)

  aviso "EMPIEZA el escalón de $VU VUs (rampa $RAMPA + régimen $DURACION). Grafana: Last 15 minutes, Servicio=All"
  avisar_capturas "$VU" & PIDS+=($!)
  "$AQUI/correr.sh" "$GRUPO" "$VU" 2>&1 | tee "$CONSOLA"
  limpiar; wait 2>/dev/null

  TESTID="$(grep -o 'testid=[^ ]*' "$CONSOLA" | head -1 | cut -d= -f2)"
  RESUMEN="$RAIZ/resultados/$GRUPO/${VU}vu/resumen-${TESTID}.json"
  if [ -z "$TESTID" ] || [ ! -f "$RESUMEN" ]; then echo "!! No se encontró el resumen de k6 de este escalón; se corta la serie."; break; fi
  mv "$RESUMEN" "$DEST/resumen-${VU}vu.json"   # queda en la carpeta de la serie, aparte de las corridas de Azure

  python3 "$AQUI/serie_resumen.py" fila "$DEST/resumen-${VU}vu.json" "$STATS" "$VMS" "$GRUPO" "$VU" "$TESTID" >> "$FILAS" \
    || { echo "!! No se pudo procesar el escalón $VU"; break; }
  python3 "$AQUI/serie_resumen.py" tabla "$FILAS" "$ENTORNO" "$DEST/comparativa.md"
  cp "$DEST/comparativa.md" "$RAIZ/resultados/integrado/comparativa.md"

  ERR="$(tail -1 "$FILAS" | python3 -c 'import json,sys; print(json.load(sys.stdin)["err_pct"])')"
  echo ">> $VU VUs: $ERR % de errores"
  if python3 -c "import sys; sys.exit(0 if float('$ERR') > float('$MAX_ERR') else 1)"; then
    echo "!! Más de $MAX_ERR % de errores: se corta la serie para no tirar el servidor. Es un resultado válido (límite alcanzado)."; break
  fi
  aviso "TERMINÓ el escalón de $VU VUs ($ERR % de errores). La carga ya paró: podés capturar el resumen de k6 y el dashboard (aparece completo)"
  if [ "$VU" != "$(echo $VUS_LIST | awk '{print $NF}')" ] || [ "$GRUPO" != "$(echo $GRUPOS | awk '{print $NF}')" ]; then
    if [ "${CONFIRMAR:-0}" = 1 ]; then read -r -p ">> Enter para seguir con el próximo escalón (se reinicia el stack)... "
    else echo ">> Pausa de $ENFRIAR s antes del próximo escalón (se reinicia el stack)"; sleep "$ENFRIAR"; fi
  fi
done
done

# Si se corrió con sudo, los archivos quedan a nombre de quien lo lanzó.
[ -n "${SUDO_USER:-}" ] && chown -R "$SUDO_USER": "$RAIZ/resultados" 2>/dev/null
echo; echo "================ LISTO ================"
echo "Tabla:      resultados/integrado/comparativa.md"
echo "Evidencia:  resultados/integrado/serie-$SERIE/  (consolas, resúmenes JSON, stats, vmstat)"
echo "Falta:      las capturas de pantalla (dashboard por escalón, Jaeger, Loki) y la sección 'Lectura' de la tabla."
