#!/usr/bin/env bash
# Una sola corrida de carga contra el entorno integrado (despliegue/), pensada para la demo en vivo.
# No reinicia nada, no mide CPU ni arma tablas: solo genera usuarios virtuales y los manda a Prometheus.
#
#   ./k6/demo-integrado.sh <grupo5|grupo12|ambos> <VUs>
#   ./k6/demo-integrado.sh grupo5 50
#   ./k6/demo-integrado.sh ambos 100      # G5 y G12 a la vez, cada uno con 100 VUs (carga total = 200)
#
# VUs: 2 (humo), 50, 100, 500 o 1000. Variables opcionales: RAMPA (def. 1m), DURACION (def. 3m).
# En Grafana (Dashboard "M6 · Viajes", http://<servidor>:3001) la variable Servicio filtra G5, G12 o ambos.
set -uo pipefail
GRUPO="${1:-}"; VUS="${2:-}"
case "$GRUPO" in grupo5|grupo12|ambos) ;; *) echo "Uso: $0 <grupo5|grupo12|ambos> <2|50|100|500|1000>"; exit 2 ;; esac
AQUI="$(cd "$(dirname "$0")" && pwd)"
ENV="$AQUI/../despliegue/.env"
[ -f "$ENV" ] || { echo "No existe despliegue/.env"; exit 1; }
if ! docker info >/dev/null 2>&1; then exec sudo -E "$0" "$@"; fi

export JWT_SECRETO="$(grep '^JWT_SECRETO_M6=' "$ENV" | cut -d= -f2-)"
export RAMPA="${RAMPA:-1m}" DURACION="${DURACION:-3m}"

for u in "G5 http://localhost:3000/health" "G12 http://localhost:3006/health" "M8 http://localhost:3098/api/v1/health" "Prometheus http://localhost:9090/-/ready"; do
  curl -sf -o /dev/null ${u#* } || { echo "!! ${u%% *} no responde en ${u#* }: levantá el stack (docker compose up -d en despliegue/)"; exit 1; }
done

if [ "$GRUPO" = ambos ]; then
  "$AQUI/correr.sh" grupo5 "$VUS" & P1=$!
  "$AQUI/correr.sh" grupo12 "$VUS" & P2=$!
  trap 'kill $P1 $P2 2>/dev/null' INT TERM
  wait $P1; wait $P2
else
  "$AQUI/correr.sh" "$GRUPO" "$VUS"
fi
