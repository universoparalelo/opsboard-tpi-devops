# Comparativa de carga: entorno integrado en servidor propio

Generada por `k6/serie-integrado.sh` a partir de los archivos que escribieron k6, `docker stats` y `vmstat`. No se transcribió nada a mano.

**Cómo leerla:** CPU de stack y de k6 son la suma de `docker stats` (100 % = 1 núcleo). CPU del servidor es el porcentaje total de la máquina (`vmstat`). Memoria: suma de los contenedores del stack. El generador de carga (k6) corre en el mismo servidor.

| Grupo | VUs | p50 | p95 | p99 | req/s | % errores | CPU stack (med/pico, núcleos %) | Mem stack (med/pico, GB) | CPU k6 (med/pico) | CPU servidor (med/pico, %) | Notas |
|---|---:|---:|---:|---:|---:|---:|---|---|---|---|---|
| G5 | 2 | 44 ms | 195 ms | 384 ms | 5,3 | 0,00 % | 78 / 286 | 1,4 / 1,5 | 1 / 3 | 14 / 22 | 0 requests fallidas; 38 viajes completados; más CPU: rabbitmq 246 %, m6 40 % |

## Entorno

```
Fecha (UTC):     2026-11-28 20:39:26
Reloj sincroniz: no
Servidor:        16 CPU, 54Gi RAM, Linux 5.15.0-119-generic
Docker:          Docker version 29.10.0, build fdd4b8e
Parámetros:      grupo=grupo5 escalones=[2] rampa=5s régimen=15s reset=restart corte>20% errores
Imágenes:
  integrado-grafana-1    grafana/grafana:11.3.0
  integrado-jaeger-1     jaegertracing/all-in-one:1.62.0
  integrado-keycloak-1   quay.io/keycloak/keycloak:23.0.6
  integrado-loki-1       grafana/loki:3.2.0
  integrado-m2-1         ghcr.io/frre-ds/2026-17-tpi-api:latest
  integrado-m3-1         ghcr.io/frre-ds/conductores-grupo15:latest
  integrado-m3-migraciones-1 ghcr.io/frre-ds/conductores-grupo15:latest
  integrado-m4-1         ghcr.io/frre-ds/m4-g03:latest
  integrado-m6-1         ghcr.io/frre-ds/m6-viajes:sha-2df04db
  integrado-m8-1         ghcr.io/frre-ds/2026-10-tpi-backend:sha-4f0aff12e6b0900d63285451fea6e2e6d0bf3b1f
  integrado-m9-1         ghcr.io/frre-ds/m9_g9:latest
  integrado-otel-collector-1 otel/opentelemetry-collector-contrib:0.111.0
  integrado-postgres-1   postgres:16-alpine
  integrado-prometheus-1 prom/prometheus:v2.55.0
  integrado-rabbitmq-1   rabbitmq:3.13-management-alpine
  integrado-redis-1      redis:7-alpine
```

## Lectura

_Pendiente: la interpretación la escribe el equipo mirando la tabla y las capturas._
