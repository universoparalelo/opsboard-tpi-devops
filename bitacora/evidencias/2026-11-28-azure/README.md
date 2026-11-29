# Evidencia · despliegue en Azure (2026-11-28)

- `g5-<VUs>.txt`, `g12-<VUs>.txt`: salida de consola de k6 por corrida (resumen completo y errores).
- `vmstat-<grupo>-<VUs>.txt`: muestras de CPU y memoria del generador `vm-k6` durante cada corrida.
- `grafana-azure.png`: dashboard con ambos grupos y los paneles de k6 (rango 22:55–23:45 UTC).
- `g5-docs.png`: Swagger UI de G5 servido a través del proxy nginx.

Resúmenes JSON de k6: `resultados/grupo{5,12}/{50,100,500,1000}vu/`.
Análisis y tabla: `resultados/comparativa.md`.
