# Revisión de enlaces y evidencia para la entrega · 30/11/2026

Esta revisión comprueba el acceso a las fuentes citadas en la [entrega técnica](../../../docs/entrega-final.md) y el [informe de resultados](../../../docs/informe-final.md), y conserva los reportes de CI. No se ejecutaron pruebas de carga ni se modificaron servicios o dashboards.

## GitHub

Se verificaron mediante la API autenticada los 32 enlaces únicos de GitHub incluidos en ambos documentos. Los repositorios, archivos y PRs fueron accesibles; los PRs citados estaban integrados. Las ejecuciones `45891429559`, `45633634419` y `45924883350` tenían conclusión `success`.

Los cuatro artefactos citados no habían caducado y se descargaron como respaldo. Se comprobó la integridad de cada ZIP. El detalle de URLs, estados, vencimientos y hashes SHA-256 está en [verificacion-github.json](verificacion-github.json).

| Respaldo local | Contenido | Vencimiento remoto informado |
|---|---|---|
| [g05-jest-reports.zip](g05-jest-reports.zip) | Tres reportes JSON de Jest | 24/02/2027 |
| [g05-semgrep-sarif.zip](g05-semgrep-sarif.zip) | Reporte SARIF de G5 | 24/02/2027 |
| [g12-vitest-reports.zip](g12-vitest-reports.zip) | Dos reportes JUnit de Vitest | 25/02/2027 |
| [g12-semgrep-sarif.zip](g12-semgrep-sarif.zip) | Reporte SARIF de G12 | 25/02/2027 |

La comprobación acredita acceso con la cuenta utilizada. La descarga de artefactos puede requerir iniciar sesión en GitHub.

## Presentación

El equipo confirmó como definitiva la presentación [M6 DevOps · Presentación 30-11 (v3)](https://docs.google.com/presentation/d/13witv2h-2ghtFIHzCT5JPgJgKCjthp_l2GhVa2MZL1k/edit). Se pudo consultar su estructura y texto: contiene 12 diapositivas. Esto verifica el acceso desde la cuenta conectada; no prueba acceso anónimo ni la disponibilidad del equipo desde el que se realizará la defensa.

La lectura del 30/11 dejó estas observaciones para la corrección colaborativa de las diapositivas:

- La diapositiva 2 dice que ambos grupos tienen el mismo contrato OpenAPI; el informe distingue diferencias en los contratos actuales.
- La diapositiva 9 sitúa la degradación a partir de 500 usuarios; el informe ya identifica degradación de latencia en 100 VUs, donde el p95 supera 2,6 s en ambos grupos.
- La diapositiva 12 presenta informe final y entrega técnica completa como pendientes, aunque ambos documentos están incorporados a la entrega. También menciona un «endpoint OTLP de la cátedra»: el despliegue ya envía telemetría por OTLP al Collector; la consigna se refiere a seleccionar una plataforma de observabilidad entre las alternativas propuestas por la cátedra.

No se modificó la presentación durante esta revisión.

## Entorno de despliegue

Los servicios de G5, G12 y Grafana se desplegaron en Azure para las pruebas documentadas del 28/11/2026. Las características del entorno están registradas en la [bitácora de despliegue](../../2026-11-28-despliegue-azure.md).

## Revisión del porcentaje de errores

La configuración local de [Grafana](../../../dashboards/m6-observabilidad.json) usa en el panel “Errores y viajes durante la prueba”:

```promql
100 * avg by (testid) (k6_http_req_failed_rate{testid=~"$testid"})
```

La consulta promedia los porcentajes de las series sin ponderarlos por su número de solicitudes. La [documentación de k6](https://grafana.com/docs/k6/latest/results-output/real-time/prometheus-remote-write/) describe que las métricas `Rate` se exportan como gauges. Un promedio entre esas series no equivale, en general, al porcentaje global de solicitudes fallidas. Esto identifica un problema de interpretación de la consulta; explicar exactamente los valores históricos de 33,6 % y 9,9 % requiere contrastar las series originales y sus etiquetas.

Los JSON de la serie del servidor permiten comprobar el resultado global directamente:

- 100 VUs: 70 solicitudes fallidas / 31 475 solicitudes × 100 = 0,2224 %, presentado como 0,22 %.
- 1000 VUs: 571 / 43 707 × 100 = 1,3064 %, presentado como 1,31 %.

La tarjeta “% errores 5xx” usa, por su parte, tasas HTTP del servidor en una ventana de un minuto y muestra el último valor no nulo. Por ello, un 0 % posterior a la carga no resume toda la corrida. También tiene un alcance distinto de k6: errores 5xx observados por el servidor frente al conjunto de fallos HTTP de las llamadas de k6 a M6 y M8.

El informe conserva los JSON como fuente de la tasa global y declara la limitación del panel. Una corrección futura debe calcular fallidas/total con contadores que cubran las mismas solicitudes y ventana temporal, y validarse contra un resumen conocido antes de presentarse como resuelta.
