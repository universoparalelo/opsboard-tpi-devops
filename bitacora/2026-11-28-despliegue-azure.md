# Despliegue en Azure y serie k6 en cloud

**Fecha:** 28/11/2026

**Responsable:** Mariano y Lautaro · Cloud y k6

## Tarea

Llevar el stack validado localmente (G5, G12, M8 real y observabilidad) a Azure for Students y ejecutar la serie formal de k6 con 50, 100, 500 y 1000 VUs por grupo.

## Infraestructura

- Suscripción Azure for Students, región East US 2, grupo `rg-m6-tpi`.
- `vm-app`: Standard_B4ms, 4 vCPU, 16 GB, SSD 64 GB, IP estática 172.177.115.88.
- `vm-k6`: Standard_D2s_v3, 2 vCPU, 8 GB, SSD 32 GB, IP estática 20.96.15.0.
- VNet 10.20.0.0/16, subred 10.20.1.0/24, IPs privadas .10 y .20.
- Docker y Compose por cloud-init. k6 v2.4.0 en `vm-k6`.
- Sin TLS: HTTP directo en 3000 (G5), 3001 (Grafana) y 3006 (G12). M8, Prometheus, Loki, Jaeger y OTel quedan solo en la VNet.

La cuota de la suscripción en East US 2 es de 6 vCPU regionales y 0 para la familia DASv5, así que el plan original de `D4as_v5` no era viable. Se usó B4ms para el stack y D2s_v3 para el generador, que juntos consumen los 6 vCPU. Los SKUs B2als_v2 y B2ats_v2 no existen en la región.

## Validación

- Health 200 de G5, G12, M8 y Grafana.
- Smoke de 2 VUs desde `vm-k6` contra las IPs privadas: G5 234 requests y 48 iteraciones sin fallas; G12 253 requests y 49 iteraciones sin fallas. Ambos con `M8_MODE=real`, es decir QR generado y validado contra el M8 del G10.
- Jaeger lista `m6-grupo5` y `m6-grupo12`.
- Loki devuelve labels de ambos servicios.
- Prometheus expone `m6_trip_transitions_total`, `m6_trip_cancellations_total` y `m6_transition_duration_seconds_*` con label `grupo` 5 y 12.
- Grafana muestra el dashboard completo de los dos grupos y los paneles de k6.

## Serie k6

Rampa 1m, régimen 3m, bajada 20s. Sin reset de bases entre corridas. El generador nunca superó 43 % de CPU (media ≤ 11 %), así que no limitó las mediciones.

| Grupo | VUs | p95 | p99 | req/s | errores |
|---|---:|---:|---:|---:|---:|
| G5 | 50 | 1,18 s | 1,52 s | 91,8 | 0,00 % |
| G5 | 100 | 2,77 s | 3,12 s | 111,5 | 1,52 % |
| G5 | 500 | 3,14 s | 55,92 s | 121,7 | 21,68 % |
| G5 | 1000 | 3,22 s | 57,97 s | 157,7 | 23,08 % |
| G12 | 50 | 0,98 s | 1,29 s | 97,9 | 0,00 % |
| G12 | 100 | 2,61 s | 3,20 s | 112,1 | 0,65 % |
| G12 | 500 | 6,21 s | 56,42 s | 124,0 | 4,96 % |
| G12 | 1000 | 26,69 s | 52,82 s | 160,5 | 10,93 % |

Hallazgos principales:

- El throughput se estanca en ~120-160 req/s por el event loop de Node (97,6 % de saturación) y las respuestas se encolan hasta el timeout de 60 s.
- El M8 del G10 es el punto crítico compartido: el timeout de 3 s genera la mayoría de los 5xx de G5.
- G5 degrada antes que G12 a 500 VUs; a 1000 VUs los dos pierden viajes, con estrategias distintas (G5 falla rápido, G12 encola).
- La memoria de `vm-app` creció de 2,7 GB a 12,7 GB, pero el consumo era de Jaeger all-in-one (10,6 GB de trazas en memoria). Los servicios M6 quedaron entre 86 y 180 MB. Jaeger se limitó a 2 GB.

## Dificultades

- El primer `vm-k6` falló con un error de ARM poco claro; se resolvió cambiando el SKU a `D2s_v3`.
- La red administrativa bloquea la salida al puerto 22. sshd se movió a 443 y el NSG se restringió al /24 administrativo.
- La IP de salida del ISP rota dentro de 45.238.250.0/24; se ajustó el NSG a ese rango.
- El `git push` inicial chocó con commits de otro integrante en `despliegue/`; se rebaseó sin conflictos.

## Evidencia

- Resúmenes k6: `resultados/grupo{5,12}/{50,100,500,1000}vu/`.
- Consola de k6 y `vmstat` del generador: `bitacora/evidencias/2026-11-28-azure/`.
- Dashboard: `bitacora/evidencias/2026-11-28-azure/grafana-azure.png`.
- Comparativa: `resultados/comparativa.md`.
- Entorno: `docs/entorno-cloud.md`.

## Siguiente acción

Dejar el entorno disponible para la defensa del lunes y borrar `rg-m6-tpi` el martes 1/12. Si se repite la medición, reiniciar las bases y los contenedores entre corridas y considerar escalar el M8.
