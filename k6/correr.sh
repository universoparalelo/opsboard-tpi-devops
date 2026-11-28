#!/usr/bin/env bash
# Lanza una corrida de k6 contra un grupo con la carga elegida y manda los resultados a Prometheus
# (para verlos en Grafana junto a la telemetría del servicio).
#
#   ./k6/correr.sh <grupo5|grupo12> <2|50|100|500|1000> [url]
#
# Variables opcionales:
#   RAMPA (def. 1m), DURACION (def. 5m, en régimen), JWT_SECRETO,
#   PORCENTAJE_CANCELACION, LEER_PORCENTAJE, PROMETHEUS_RW.
#   AUTH_MODE: hs256 (G5), demo (G12) o token.
#   M8_MODE: none, mock o real (def. real).
#   M8_BASE_URL (def. http://localhost:3098), M8_GENERATE_PATH, M8_AUTH_HEADER.
#   TOKEN_SYSTEM/DRIVER/CLIENT y FIXED_DRIVER_ID/FIXED_CLIENT_ID para AUTH_MODE=token.
# Ejemplo de prueba rápida:  RAMPA=5s DURACION=15s ./k6/correr.sh grupo5 2
# Usa la imagen Docker de k6: no hace falta instalarlo.
set -euo pipefail

GRUPO="${1:-}"; VUS="${2:-}"; URL="${3:-}"
case "$GRUPO" in
  grupo5)  URL="${URL:-http://localhost:3000}"; AUTH_MODE="${AUTH_MODE:-hs256}" ;;
  grupo12) URL="${URL:-http://localhost:3006}"; AUTH_MODE="${AUTH_MODE:-demo}" ;;
  *) echo "Uso: $0 <grupo5|grupo12> <2|50|100|500|1000> [url]"; exit 2 ;;
esac
case "$VUS" in 2|50|100|500|1000) ;; *) echo "VUs debe ser 2, 50, 100, 500 o 1000"; exit 2 ;; esac

AQUI="$(cd "$(dirname "$0")" && pwd)"
TEST_ID="${GRUPO}-${VUS}vu-$(date +%Y%m%d-%H%M%S)"
SALIDA="$AQUI/../resultados/${GRUPO}/${VUS}vu"
mkdir -p "$SALIDA"

echo ">> k6: $GRUPO · $VUS VUs · $URL · auth=$AUTH_MODE · m8=${M8_MODE:-real} · testid=$TEST_ID"
# --network host: k6 llega a localhost (servicio y Prometheus) desde el contenedor.
# --user: que los archivos de resultados queden a nombre de quien corre el script, no de otro usuario.
docker run --rm -i --network host --user "$(id -u):$(id -g)" \
  -v "$AQUI:/k6:ro" -v "$SALIDA:/salida" \
  -e BASE_URL="$URL" -e BASE_PATH="${BASE_PATH:-}" -e VUS="$VUS" \
  -e RAMPA="${RAMPA:-1m}" -e DURACION="${DURACION:-5m}" \
  -e AUTH_MODE="$AUTH_MODE" \
  -e JWT_SECRETO="${JWT_SECRETO:-secreto-de-desarrollo-cambiar-en-entornos-compartidos}" \
  -e TOKEN_SYSTEM="${TOKEN_SYSTEM:-}" -e TOKEN_DRIVER="${TOKEN_DRIVER:-}" -e TOKEN_CLIENT="${TOKEN_CLIENT:-}" \
  -e FIXED_DRIVER_ID="${FIXED_DRIVER_ID:-}" -e FIXED_CLIENT_ID="${FIXED_CLIENT_ID:-}" \
  -e PORCENTAJE_CANCELACION="${PORCENTAJE_CANCELACION:-15}" -e LEER_PORCENTAJE="${LEER_PORCENTAJE:-20}" \
  -e M8_MODE="${M8_MODE:-real}" -e M8_BASE_URL="${M8_BASE_URL:-http://localhost:3098}" \
  -e M8_GENERATE_PATH="${M8_GENERATE_PATH:-/api/v1/documents/qr/generate}" -e M8_AUTH_HEADER="${M8_AUTH_HEADER:-}" \
  -e K6_PROMETHEUS_RW_SERVER_URL="${PROMETHEUS_RW:-http://localhost:9090/api/v1/write}" \
  -e K6_PROMETHEUS_RW_TREND_STATS="p(50),p(95),p(99),avg,max" \
  grafana/k6:0.54.0 run \
    -o experimental-prometheus-rw \
    --tag testid="$TEST_ID" --tag grupo="$GRUPO" --tag vus="$VUS" --tag auth="$AUTH_MODE" \
    --summary-export=/salida/resumen-"$TEST_ID".json \
    /k6/escenarios/ciclo-de-viaje.js

echo ">> Resumen guardado en resultados/${GRUPO}/${VUS}vu/resumen-${TEST_ID}.json"
