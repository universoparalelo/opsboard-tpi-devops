#!/usr/bin/env bash
# Corre k6 desde vm-k6 contra las IPs privadas de vm-app, sin Docker.
# Uso: ./k6/correr-azure.sh <grupo5|grupo12> <2|50|100|500|1000>
#
# Variables:
#   BASE_URL, AUTH_MODE, JWT_SECRETO, M8_MODE, M8_BASE_URL, RAMPA, DURACION
#   K6_PROMETHEUS_RW_SERVER_URL (def. http://10.20.1.10:9090/api/v1/write)
set -euo pipefail

GRUPO="${1:-}"; VUS="${2:-}"
case "$GRUPO" in
  grupo5)  URL="${BASE_URL:-http://10.20.1.10:3000}"; AUTH_MODE="${AUTH_MODE:-hs256}" ;;
  grupo12) URL="${BASE_URL:-http://10.20.1.10:3006}"; AUTH_MODE="${AUTH_MODE:-demo}" ;;
  *) echo "Uso: $0 <grupo5|grupo12> <2|50|100|500|1000>"; exit 2 ;;
esac
case "$VUS" in 2|50|100|500|1000) ;; *) echo "VUs debe ser 2, 50, 100, 500 o 1000"; exit 2 ;; esac

AQUI="$(cd "$(dirname "$0")" && pwd)"
TEST_ID="${GRUPO}-${VUS}vu-$(date +%Y%m%d-%H%M%S)"
SALIDA="$AQUI/../resultados/${GRUPO}/${VUS}vu"
mkdir -p "$SALIDA"

echo ">> k6: $GRUPO · $VUS VUs · $URL · auth=$AUTH_MODE · m8=${M8_MODE:-real} · testid=$TEST_ID"
K6_PROMETHEUS_RW_SERVER_URL="${K6_PROMETHEUS_RW_SERVER_URL:-http://10.20.1.10:9090/api/v1/write}" \
K6_PROMETHEUS_RW_TREND_STATS="p(50),p(95),p(99),avg,max" \
k6 run \
  -o experimental-prometheus-rw \
  --tag testid="$TEST_ID" --tag grupo="$GRUPO" --tag vus="$VUS" --tag auth="$AUTH_MODE" \
  --summary-export="$SALIDA/resumen-$TEST_ID.json" \
  -e BASE_URL="$URL" -e BASE_PATH="${BASE_PATH:-}" -e VUS="$VUS" \
  -e RAMPA="${RAMPA:-1m}" -e DURACION="${DURACION:-3m}" \
  -e AUTH_MODE="$AUTH_MODE" \
  -e JWT_SECRETO="${JWT_SECRETO:-secreto-de-desarrollo-cambiar-en-entornos-compartidos}" \
  -e M8_MODE="${M8_MODE:-real}" -e M8_BASE_URL="${M8_BASE_URL:-http://10.20.1.10:3098}" \
  -e M8_GENERATE_PATH="${M8_GENERATE_PATH:-/api/v1/documents/qr/generate}" \
  -e M8_AUTH_HEADER="${M8_AUTH_HEADER:-}" \
  -e PORCENTAJE_CANCELACION="${PORCENTAJE_CANCELACION:-15}" \
  -e LEER_PORCENTAJE="${LEER_PORCENTAJE:-20}" \
  "$AQUI/escenarios/ciclo-de-viaje.js"

echo ">> Resumen guardado en resultados/${GRUPO}/${VUS}vu/resumen-${TEST_ID}.json"
