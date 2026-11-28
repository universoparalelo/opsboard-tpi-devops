# Comparativa 50 / 100 / 500 / 1000 VUs

Corridas del **2026-11-28** contra el stack desplegado en Azure (East US 2). Generador k6 en `vm-k6`, separado del servicio. Rampa 1m, régimen 3m, bajada 20s. Sin reset de bases entre corridas.

| Grupo | VUs | p50 | p95 | p99 | req/s | % errores | CPU app (med/pico) | Memoria app (med/pico) | CPU k6 (med/pico) | Notas |
|---|---:|---:|---:|---:|---:|---:|---|---|---|---|
| G5 | 50 | 31 ms | 1,18 s | 1,52 s | 91,8 | 0,00 % | 40 / 60 % | 2,7 / 3,5 GB | 5,5 / 7 % | 4032 viajes completados |
| G5 | 100 | 129 ms | 2,77 s | 3,12 s | 111,5 | 1,52 % | 54 / 69 % | 4,3 / 5,3 GB | 5,7 / 7 % | 408 respuestas 5xx por timeout de M8 (3 s) |
| G5 | 500 | 70 ms | 3,14 s | 55,92 s | 121,7 | 21,68 % | 64 / 71 % | 5,9 / 6,7 GB | 8,2 / 43 % | 5298 5xx; 329 viajes completados |
| G5 | 1000 | 59 ms | 3,22 s | 57,97 s | 157,7 | 23,08 % | 65 / 77 % | 7,6 / 8,9 GB | 11,1 / 23 % | 5031 5xx; 251 viajes completados |
| G12 | 50 | 38 ms | 0,98 s | 1,29 s | 97,9 | 0,00 % | 62 / 76 % | 8,8 / 9,3 GB | 5,5 / 7 % | 4288 viajes completados |
| G12 | 100 | 135 ms | 2,61 s | 3,20 s | 112,1 | 0,65 % | 63 / 76 % | 9,7 / 10,4 GB | 5,8 / 7 % | 10 5xx; 4784 completados |
| G12 | 500 | 57 ms | 6,21 s | 56,42 s | 124,0 | 4,96 % | 69 / 78 % | 10,9 / 11,7 GB | 7,2 / 14 % | 647 5xx; 4544 completados |
| G12 | 1000 | 86 ms | 26,69 s | 52,82 s | 160,5 | 10,93 % | 69 / 86 % | 12,0 / 12,7 GB | 9,0 / 20 % | 1206 5xx; 4193 completados |

Evidencia: `bitacora/evidencias/2026-11-28-azure/` (consola de k6 y `vmstat` del generador), resúmenes en `resultados/grupo{5,12}/{50,100,500,1000}vu/` y captura del dashboard en la misma carpeta de evidencias.

## Lectura

- **El generador no limitó las corridas.** `vm-k6` nunca pasó 43 % de CPU (media ≤ 11 %) y tuvo al menos 54 % de idle. El cuello estuvo en `vm-app`.
- **Meseta de throughput.** G5 se estabiliza en ~120-158 req/s y G12 en ~124-160 req/s. Con 4 vCPU, el event loop de Node llega a 97,6 % de saturación y las respuestas se encolan: por eso p99 llega a ~56-58 s y hay requests que agotan el timeout de 60 s de k6.
- **M8 es el punto crítico compartido.** G5 y G12 esperan la validación de QR contra el M8 del G10 con timeout de 3 s. Con carga, el M8 no responde a tiempo y aparecen los 5xx. G5 lo sufre más porque además publica eventos a RabbitMQ y usa Redis para idempotencia.
- **G5 degrada antes que G12.** A 500 VUs G5 tiene 21,68 % de errores y 329 viajes completados; G12 tiene 4,96 % y 4544. A 1000 VUs G12 conserva más viajes (4193) pero con p95 de 26,69 s: cola larga en lugar de error.
- **La memoria creció por Jaeger, no por M6.** El total de la VM pasó de 2,7 GB a 12,7 GB, pero `docker stats` mostró que Jaeger all-in-one retenía 10,6 GB de trazas en memoria. Los servicios M6 se mantuvieron entre 86 y 180 MB. Jaeger quedó limitado a 2 GB después de la serie.
- **La serie es acumulativa, no aislada.** Cada corrida arrancó con las bases y la telemetría de la anterior. Los números describen el comportamiento bajo carga sostenida del mismo entorno; no son ocho laboratorios independientes.

## Recomendaciones

1. Desacoplar o escalar el M8, o subir su timeout, antes de exigir 500+ VUs.
2. Particionar G5 y G12 en VMs separadas si se quiere medir el límite de cada uno sin competencia.
3. Reiniciar las bases y los contenedores entre corridas para comparaciones limpias.
4. Revisar el event loop: un solo proceso Node por servicio fija el techo de RPS. Cluster o réplicas por detrás de un proxy.
5. Mover la observabilidad a otra VM si se mide performance: Prometheus, Loki y Jaeger consumen CPU y disco en la misma máquina, y Jaeger all-in-one retiene todas las trazas en memoria.
