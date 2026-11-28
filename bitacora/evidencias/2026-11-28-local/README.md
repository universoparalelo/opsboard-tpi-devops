# Validación local · 2026-11-28

**Objetivo:** validar el stack único local con G5, G12, el M8 real del G10 y el dashboard común. Esta es la base que se replica en Azure.

## Stack

Un solo `docker compose`:

```bash
docker compose --env-file deploy/local/.env -f deploy/local/compose.yml up -d
```

| Servicio | Imagen | URL local |
|---|---|---|
| G5 M6 | `ghcr.io/frre-ds/m6-viajes:sha-2df04db` | http://localhost:3000 |
| G12 M6 | `ghcr.io/frre-ds/m6-viajes-g12:sha-37db0f6` | http://localhost:3006 |
| M8 G10 | `ghcr.io/frre-ds/2026-10-tpi-backend:sha-4f0aff12e6b0900d63285451fea6e2e6d0bf3b1f` | http://localhost:3098 |
| Grafana | `grafana/grafana:11.3.0` | http://localhost:3001 |

G5 usa M8 real con `VALIDADOR_QR=m8`. G12 usa M8 real y `ENABLE_DEMO_AUTH=true` solo para este entorno local.

## k6 · 2 VUs

| Grupo | Test ID | Checks | Fallas | p95 | Completados | Cancelados | Lecturas |
|---|---|---|---:|---:|---:|---:|---:|
| G5 | `grupo5-2vu-20261128-183157` | 225/225 | 0 % | 86,71 ms | 42 | 5 | 3 |
| G12 | `grupo12-2vu-20261128-183243` | 225/225 | 0 % | 77,57 ms | 39 | 10 | 9 |

Ambas corridas usaron `M8_MODE=real`: el QR se generó en M8 antes de `start`.

Resúmenes:

- [`resultados/grupo5/2vu/resumen-grupo5-2vu-20261128-183157.json`](../../../resultados/grupo5/2vu/resumen-grupo5-2vu-20261128-183157.json)
- [`resultados/grupo12/2vu/resumen-grupo12-2vu-20261128-183243.json`](../../../resultados/grupo12/2vu/resumen-grupo12-2vu-20261128-183243.json)

## Métricas en Prometheus

Para los dos servicios:

| Métrica | G5 | G12 |
|---|---|---|
| `m6_trip_transitions_total` | Sí | Sí |
| `m6_trip_cancellations_total` | Sí | Sí |
| `m6_transition_duration_seconds_count` | Sí | Sí |
| `http_server_request_duration_seconds_count` | Sí | Sí |
| `process_cpu_utilization` / `process_memory_usage` | Sí | Sí |
| `db_client_operation_duration_seconds` | Sí | Sí |

## Trazas

- G5: `7834d10b225d9315051adabee84fa79e`, con `trip.START` y `m8.validarCodigo`.
- G12: `30aebe20b72011a196c39e228a0d7957`, con `trip.START` y `m8.qr.verify`.
- Loki devuelve logs para `service_name=m6-grupo5` y `service_name=m6-grupo12`.

## Corrección del collector

G5 y G12 exportaban los mismos nombres de métrica con descripciones (`HELP`) distintas. El exporter Prometheus rechazaba la familia completa y las series aparecían y desaparecían. El processor `transform` de [`observabilidad/otel-collector-config.yaml`](../../../observabilidad/otel-collector-config.yaml) normaliza esas descripciones. Después del cambio, el collector no registra errores y las series se mantienen.

## Evidencia

- [Dashboard con ambos servicios](2026-11-28-dashboard-all.png)
- [Dashboard G5](2026-11-28-dashboard-g5.png)
- [Dashboard G12](2026-11-28-dashboard-g12.png)
- [Traza G5 → M8](2026-11-28-jaeger-g5-m8.png)
- [Traza G12 → M8](2026-11-28-jaeger-g12-m8.png)

## Pendiente para Azure

- Reemplazar `ENABLE_DEMO_AUTH=true` de G12 por Keycloak.
- Exponer G5, G12, M8 (solo generación de QR) y Grafana con proxy/TLS.
- Ejecutar 50/100/500/1000 VUs desde GitHub Actions contra la URL pública.
- Completar `docs/entorno-cloud.md` con VM, región, recursos y costos.
