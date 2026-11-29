# Serie k6 en el entorno integrado (servidor propio)

**Fecha:** 28/11/2026

**Responsable:** Cele · Cloud y k6

## Tarea

Montar en un servidor propio, con un único `docker-compose.yml`, los módulos de otros grupos que ya publicaron su imagen junto con M6 (Grupo 5) y la observabilidad, y medir M6 con la serie oficial de k6 (50, 100, 500 y 1000 VUs). El objetivo es tener una segunda medición, independiente de Azure, sobre un entorno con los demás módulos arriba.

## Entorno

- Servidor Ubuntu (Linux 5.15) con **16 CPU, 54 GB de RAM** y 817 GB de disco libres. Es compartido: corre también un contenedor ajeno (`simular`) que no se tocó.
- Un solo compose en [`despliegue/`](../despliegue/README.md) con Keycloak (realm de la cátedra), PostgreSQL, Redis y RabbitMQ compartidos, y los módulos **M2** (G17), **M3** (G15), **M4** (G03), **M6** (G05, `sha-2df04db`), **M8** (G10, el mismo `sha-4f0aff12…` que usa Azure) y **M9** (G09). Más Collector, Jaeger, Prometheus, Loki y Grafana (3001).
- **Quedan afuera M5 y M7**, porque ningún grupo publicó imagen todavía.
- k6 corre **en el mismo servidor** (imagen `grafana/k6:0.54.0`), con el mismo escenario "ciclo de viaje" que en Azure: crear, arribar, generar QR en M8, iniciar, finalizar o cancelar (~15 %).
- Parámetros: rampa 1 min + régimen 3 min, `RESET=restart` (reinicia contenedores y conserva los datos), pausa de 60 s entre escalones. Umbrales del escenario: `p(95) < 1500 ms` y `errores < 5 %`.

## Qué se hizo

1. Se armó el compose con las imágenes publicadas en GHCR y se levantó en el servidor (`docker compose up -d`).
2. Se corrigieron en el camino: permisos de Docker (`sudo`), el puerto 8000 ocupado por otro contenedor (M4 pasó a 8010) y un mapeo de puertos mal editado en Grafana (`3001:3000`).
3. Se vio el dashboard de M6 vacío durante un rato. La causa fue el **reloj**: el servidor tiene la hora desfasada respecto de la del navegador (`timedatectl` informa `NTPSynchronized: no`) y la ventana "Last 15 minutes" no pisaba los datos. Al ampliar el rango aparecieron.
4. Se escribió [`k6/serie-integrado.sh`](../k6/serie-integrado.sh): corre los cuatro escalones, mide CPU y memoria de cada contenedor (`docker stats`) y del servidor (`vmstat`) en paralelo, guarda la consola y el resumen JSON de k6 y arma la tabla. Los números salen de esos archivos, no de transcripción manual.
5. Se corrió una prueba de humo de 2 VUs (`serie-20261128-203926`, 0 % de errores) y después la serie completa (`serie-20261128-205236`).

## Resultados

| VUs | p50 | p95 | p99 | req/s | % errores | Viajes completados | CPU servidor (med/pico) | CPU k6 (pico) |
|---:|---:|---:|---:|---:|---:|---:|---|---:|
| 50 | 127 ms | 628 ms | 850 ms | 98,1 | 0,00 % | 4325 | 30 / 37 % | 23 % |
| 100 | 310 ms | 1,50 s | 2,02 s | 120,3 | 0,22 % | 5286 | 31 / 39 % | 34 % |
| 500 | 2,16 s | 4,57 s | 5,27 s | 172,1 | 0,46 % | 7433 | 35 / 46 % | 61 % |
| 1000 | 5,24 s | 9,01 s | 10,22 s | 163,5 | 1,31 % | 6850 | 34 / 45 % | 101 % |

Tabla completa (CPU y memoria del stack, módulos que más consumen) en [`resultados/resultados-server/integrado/comparativa.md`](../resultados/resultados-server/integrado/comparativa.md). Los datos crudos de cada escalón están en la carpeta `serie-20261128-205236/` de esa ruta.

Checks que fallaron (según la consola de k6):

| VUs | Checks fallidos |
|---:|---|
| 50 | ninguno (23 812 de 23 812) |
| 100 | "generar QR M8": 70 de 5356 |
| 500 | "generar QR M8": 50 de 7640 · "inicio": 157 de 7590 |
| 1000 | "inicio": 488 de 7471 · "finalizar": 27 · "arribo": 24 · "crear viaje": 12 de 8946 · "generar QR M8": 11 · "cancelar": 4 |

## Lectura

- **Hasta 100 VUs el servicio se comporta bien**: 0 % y 0,22 % de errores. A 100 VUs el p95 queda en 1,49 s, apenas por debajo del umbral de 1,5 s.
- **A partir de 500 VUs la latencia sube de golpe sin que suban los errores**: el p50 pasa de 310 ms a 2,16 s y a 5,24 s. Los errores se mantienen bajos (0,46 % y 1,31 %), pero el umbral de p95 se incumple en 500 y 1000 (k6 los marca con ✗). La degradación es una **cola larga más que una caída**.
- **El throughput se estanca en ~165-170 req/s**: de 500 a 1000 VUs casi no cambia (172,1 → 163,5) y los viajes completados incluso bajan (7433 → 6850). Cargar el doble de usuarios no procesa más trabajo, solo lo encola.
- **El límite no es el hardware del servidor**: la CPU total mediana no pasa del 35 % (pico 46 %) y la memoria del stack llega a 3,5 GB de 54. k6 llegó a un pico de 101 % de un núcleo (de 16), así que tampoco limitó la medición.
- **La meseta apunta a un cuello de botella por servicio y no por máquina, pero el dashboard descarta dos sospechosos**: la saturación del event loop de M6 llegó a un máximo de ~69 % (en Azure había llegado a ~98 %) y el p95 de PostgreSQL no pasó de 52 ms. Ni el event loop de M6 ni su base parecen saturados. M8 llegó a ~2,5 núcleos a 1000 VUs y es un candidato, pero el p50 de la acción CREATE de M6 también se degrada (media 1,2 s, máx. 6,4 s), así que no se explica solo por M8. Las trazas de Jaeger (sección siguiente) muestran dónde se va el tiempo.
- **Los errores de M6 son todos 503**: el panel "Respuestas con error (4xx / 5xx)" muestra solo códigos 503 (media 0,76 req/s, máx. 6,44 req/s) y ningún 500. Un 503 es típico de una dependencia que no responde, y los checks que más fallan son "generar QR M8" e "inicio". Es coherente con lo que pasó en Azure (timeout de 3 s hacia M8), pero **no está confirmado** que acá sea la misma causa.
- **RabbitMQ consume ~250 % de CPU en todos los escalones, incluso sin carga** (ya se había visto el mismo valor con el stack en reposo, antes de la serie). No se debe atribuir a la carga de M6. Queda pendiente entender por qué.
- **Jaeger retiene trazas en memoria**: 1,6 GB (50 VUs) → 2,6 GB (1000 VUs), y llegó a 284 % de CPU a 100 VUs. Igual que en Azure, conviene limitarlo o moverlo si se mide rendimiento.

## Qué muestran las trazas (Jaeger)

Se filtraron en Jaeger las trazas de `m6-grupo5` de más de 3 s, de la parte final de la corrida de 1000 VUs. Las más lentas son pedidos HTTP de M6 (`POST /trips/:tripId/start` y `/complete`, de 21 a 22 spans). Se abrió la de **3,08 s** (`POST /trips/:tripId/start`) y su cascada se reparte así:

| Paso dentro del pedido | Tiempo | % de los 3,08 s |
|---|---:|---:|
| Esperar una conexión del pool de PostgreSQL (`pg-pool.connect`, 1.ª vez) | 1,63 s | 53 % |
| Esperar una conexión del pool (2.ª vez) | 0,59 s | 19 % |
| Esperar una conexión del pool (3.ª vez) | 0,42 s | 14 % |
| Llamada a M8 (`m8.validarCodigo`) | 0,42 s | 14 % |
| Todas las consultas SQL (`SELECT`, `BEGIN`, `UPDATE`, `INSERT`, `COMMIT`) y las operaciones de Redis | unos ms cada una | < 1 % |

- **Cerca del 86 % del tiempo (2,64 s) es espera de conexión al pool de PostgreSQL, no trabajo.** Las consultas en sí tardan entre 1,6 y 7,7 ms. Esto explica por qué el p95 de PostgreSQL del dashboard (52 ms) y el event loop (~69 %) parecían sanos: el tiempo se pierde antes de ejecutar la consulta, esperando turno.
- **M8 aporta 0,42 s (14 %) en esta traza**, no la mayor parte. La hipótesis de que M8 era el cuello de botella no se sostiene para este pedido.
- **El pedido pide una conexión tres veces seguidas** y espera en cada una.
- **Causa probable en el código:** el pool está fijado en `max: 10` conexiones, con 5 s de tiempo máximo de espera (`m6-viajes/src/viajes/infraestructura/postgres/conexion.ts`). Con 1000 usuarios, esas 10 conexiones se disputan entre cientos de pedidos concurrentes.
- **Alcance:** es **una sola traza**. Antes de afirmarlo hay que abrir al menos otras dos de las lentas (hay `a62f476`, `9e1302e` y `b055797` en la misma ventana) y comprobar que repiten el patrón. Tampoco se probó todavía el efecto de subir el tamaño del pool.

## Observaciones sobre el dashboard (a revisar antes de presentarlo)

Surgen de las capturas de Grafana de esta serie:

- **Funciona con las dos corridas a la vez**: el selector "Corrida k6" lista cada ejecución (`grupo5-1000vu-…`, `grupo5-100vu-…`, `grupo5-2vu-…`) y los paneles de M6, las tres métricas propias, la saturación del event loop y la latencia de PostgreSQL muestran datos. La tasa de cancelación (14,1 % y 15,0 %) coincide con el 15 % que genera el escenario. M9 también aparece con su telemetría (`m9-grupo9`).
- **Hay una diferencia a investigar en el panel "Errores y viajes durante la prueba"**: para la corrida de 1000 VUs muestra `% fallidos` con media 33,6 % y máximo 52,9 %, y para la de 100 VUs media 9,9 %. El resumen de k6 de esas mismas corridas da 1,31 % y 0,22 %. Las latencias de ese mismo gráfico sí coinciden con k6 (p50 de 5,28 s a 1000 VUs). Hasta entender de dónde sale ese porcentaje, **para los errores conviene citar el resumen de k6 y no ese panel**.
- **La tarjeta "% errores 5xx" del bloque Resumen marca 0 %** después de la corrida, aunque hubo 503. Parece que muestra el último valor de la ventana (cuando ya no hay carga) y no el de la corrida. Para ver los errores, usar el panel "Respuestas con error (4xx / 5xx)".

## Comparación con Azure (G5)

| VUs | Azure p95 | Azure % errores | Servidor propio p95 | Servidor propio % errores |
|---:|---:|---:|---:|---:|
| 50 | 1,18 s | 0,00 % | 628 ms | 0,00 % |
| 100 | 2,77 s | 1,52 % | 1,50 s | 0,22 % |
| 500 | 3,14 s | 21,68 % | 4,57 s | 0,46 % |
| 1000 | 3,22 s | 23,08 % | 9,01 s | 1,31 % |

No son comparables uno a uno. Azure usó 4 vCPU con k6 en otra VM; este servidor tiene 16 CPU y k6 en la misma máquina. En Azure la observabilidad y M8 comparten la VM con G5 y G12 corriendo a la vez. Acá M8 comparte PostgreSQL, Redis y RabbitMQ con el resto del stack. Lo que sí se puede decir es que, con más CPU disponible, G5 **no pierde peticiones** a 500 y 1000 VUs, pero la latencia sigue degradándose.

## Dificultades

- El reloj del servidor no está sincronizado: las horas de los archivos (UTC del servidor) no coinciden con las del navegador. No afecta a los números de k6, solo a la ventana de tiempo de Grafana.
- Un `--force-recreate` de Grafana borró su base interna (el contenedor no tiene volumen) y cerró la sesión de login. Lo mismo vale para Prometheus: si se recrea el contenedor, se pierden las corridas que aparecen en el selector "Corrida k6".

## Limitaciones de esta medición

- **Una sola corrida por escalón**, sin repetir. No hay variabilidad entre corridas.
- **Serie acumulativa**: con `RESET=restart` las bases conservan los viajes de los escalones anteriores, igual que en Azure.
- **Solo M6 y M8 reciben carga.** M2, M3, M4 y M9 estuvieron levantados y sanos, pero k6 no los usa: el escenario solo llama a M6 (que a su vez llama a M8). "Entorno integrado" significa que están corriendo juntos, no que se midió su interacción.
- **M3 y M4 no se verificaron de punta a punta** más allá de que sus contenedores arrancaron.
- Los porcentajes de CPU de `docker stats` son por núcleo (100 % = 1 núcleo) y se suman entre contenedores.

## Evidencia

- Capturas: [`bitacora/evidencias/2026-11-28-server-quitex/evidencias.pdf`](evidencias/2026-11-28-server-quitex/evidencias.pdf) (una página por escalón y una adicional).
- Resultados crudos y tabla: [`resultados/resultados-server/integrado/`](../resultados/resultados-server/integrado/) (consolas de k6, resúmenes JSON, `docker stats`, `vmstat`, `entorno.txt`).
- Script y ayudante: [`k6/serie-integrado.sh`](../k6/serie-integrado.sh) y [`k6/serie_resumen.py`](../k6/serie_resumen.py).
- Entorno: [`despliegue/`](../despliegue/README.md).

## Siguiente acción

- Sincronizar el reloj del servidor (`sudo timedatectl set-ntp true`) y repetir la serie desde cero (`RESET=limpio`) si se quiere comparar de forma limpia.
- Abrir otras trazas lentas para confirmar que la espera del pool de PostgreSQL se repite, y mirar también una de CREATE.
- Hacer una medición controlada con otro tamaño de pool (por ejemplo 20 y 50) para ver si baja la latencia y los 503. Hoy el tamaño está fijo en el código de G5 (`max: 10`); habría que proponerles a G5 hacerlo configurable por variable de entorno. Ojo: PostgreSQL tiene un límite de conexiones por defecto (100) y en este stack lo comparten todos los módulos.
- Confirmar con los logs de M6 de dónde vienen los 503 (si son por el timeout de 5 s del pool o por M8).
- Revisar de dónde sale el `% fallidos` del panel de k6 y por qué difiere del resumen de k6.
- Investigar el consumo constante de RabbitMQ.
- Correr k6 desde otra máquina si se quiere separar el generador del servicio.
- Completar la verificación de M3 y M4 (o sacarlos del compose si no se usan en la demo).
