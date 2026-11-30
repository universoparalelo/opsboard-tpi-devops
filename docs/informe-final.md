# Informe final de resultados · M6

**DevOps · UTN FRRe · 2026 · Grupo 8** · **Versión:** 1.0, 30/11/2026.
**Mediciones analizadas:** 28/11/2026. **Repositorio de evidencia:** OpsBoard, con documentación incorporada hasta el 30/11/2026.

Este informe analiza el comportamiento de M6 durante las pruebas de carga y complementa la [entrega técnica](entrega-final.md). Para responder al apartado “Informe de resultados” de la [consigna oficial](https://docs.google.com/document/d/1mScU5ACgixtbmfZBUc9zhQpp0omj73Q8TBXD0pNfNaA/edit?tab=t.0), primero describe el escenario y las condiciones de ejecución; luego compara las latencias, los errores y el consumo de recursos, y relaciona esos resultados con las métricas propias del módulo. A partir de ese análisis se presentan las limitaciones y las mejoras recomendadas.

La elaboración se apoya en las pruebas ya realizadas: las tablas HTTP se calcularon desde los resúmenes JSON conservados, mientras que las observaciones de recursos y trazas se tomaron de los registros citados en cada sección. Por lo tanto, este documento reúne y analiza la evidencia disponible sin incorporar nuevas ejecuciones de carga.

## 1. Resumen de resultados

Las ocho corridas realizadas en Azure cubren cuatro niveles de concurrencia para cada implementación de M6, G5 y G12. La comparación muestra una degradación progresiva: con 50 VUs, ambas registraron cero fallas HTTP y un p95 inferior a 1,2 s; al pasar a 100 VUs, ese percentil superó 2,6 s en los dos grupos. Con 500 y 1000 VUs aparecieron esperas mucho más largas y mayores tasas de error, hasta alcanzar un p99 de aproximadamente 53–58 s.

Esta degradación también se refleja en el resultado funcional. En Azure, G5 pasó de 4032 viajes completados en 50 VUs a 251 en 1000 VUs, mientras que G12 pasó de 4288 a 4193. Como los conteos pertenecen a corridas individuales con rampa, duración y estado acumulado propios, deben leerse junto con las condiciones del experimento. Aun con esa limitación, permiten entender por qué el p95 relativamente menor de G5 bajo carga extrema no alcanza para afirmar que tuvo un mejor desempeño: coincide con más fallas y muchas menos finalizaciones.

La serie complementaria en un servidor propio independiente de Azure aporta otra observación sobre G5. En esa máquina, los servicios y el generador k6 compartieron los recursos. Se registró hasta 1,31 % de errores, aunque el p95 alcanzó 9,005 s en 1000 VUs. Al investigar una de las solicitudes lentas, una traza de 3,08 s mostró aproximadamente 2,64 s de espera por conexiones a PostgreSQL. Ese hallazgo justifica estudiar el pool de conexiones, con la precaución de que una sola traza todavía no permite explicar el conjunto de las solicitudes lentas.

Estos resultados se interpretan de acuerdo con el propósito de la consigna, que pide reconocer y explicar el comportamiento bajo carga, incluso cuando haya degradación en 1000 VUs. El script utiliza como referencias un p95 menor a 1500 ms y errores menores al 5 %. Estos valores también figuran entre los criterios técnicos del modo `serie` en las propuestas integradas de [G5](https://github.com/FRRe-DS/2026-05-TPI/blob/33da65d/k6/PROPUESTA.md) y [G12](https://github.com/FRRe-DS/2026-12-TPI/blob/8713da1/k6/PROPUESTA.md). Por ello, su incumplimiento debe reconocerse al evaluar esos criterios, aunque no constituya por sí mismo un incumplimiento académico: la cátedra no impone esos umbrales de rendimiento a 1000 VUs.

## 2. Diseño de la prueba

### Antecedentes y alcance de la nueva documentación

La [bitácora de implementación k6](../bitacora/2026-11-27-implementacion-k6-g05-g12.md), incorporada después de la primera redacción de este informe, registra las propuestas de G5 y G12 y los PRs de implementación integrados el 29/11. El [registro general](../README.md) también deja constancia de la autorización de ambos grupos para la serie Azure con M8 real. Esta evidencia permite completar el apartado de coordinación sin alterar los resultados históricos.

Las propuestas y las corridas analizadas comparten el ciclo de viaje, los cuatro niveles de VUs, el perfil de 1 minuto de rampa, 3 de régimen y 20 segundos de bajada, y los porcentajes de cancelación y lectura. Sin embargo, las propuestas describen generación desde GitHub Actions, QR simulado, ejecución de G5/G12 en paralelo y una prueba adicional de límites a 500 VUs. La serie Azure registrada utilizó una VM dedicada, M8 real y corridas sucesivas por grupo. Además, la propuesta de G12 restringía el uso de autenticación demo a un entorno privado o restringido, mientras que el despliegue documentado expuso la API por HTTP con ese modo habilitado. Estas diferencias deben quedar explícitas; la autorización general para la carga con M8 real no documenta por sí sola la aceptación de cada cambio de condición.

Por tanto, el informe conserva los JSON de OpsBoard como fuente de las mediciones del 28/11. La nueva entrada acredita la integración de los workflows manuales, pero no aporta resultados de su ejecución ni de la prueba adicional de límites. Tampoco la incorporación posterior del [esquema SQL de M7](../despliegue/modulos/m7/schema.sql) demuestra que se hayan ejercitado pagos durante las corridas analizadas.

### 2.1. Usuarios, iteraciones y caminos

Para interpretar las cifras anteriores, es necesario distinguir la concurrencia del volumen de trabajo realizado. El [escenario de k6](../k6/escenarios/ciclo-de-viaje.js) utiliza `ramping-vus`, que permite aumentar y reducir progresivamente la cantidad de usuarios virtuales. Cada VU repite el escenario, y cada una de esas repeticiones constituye una iteración con varias solicitudes HTTP. Dentro de ella, el mismo VU asume sucesivamente distintos roles, por lo que representa un ejecutor del flujo y no de manera literal a una sola persona del sistema.

Aunque todos los VUs ejecutan el mismo programa, las decisiones aleatorias que se toman en cada iteración pueden llevarlos por recorridos diferentes. Así, un VU puede cancelar un viaje en una repetición y completarlo en la siguiente, sin quedar asociado a un camino fijo. Siempre que las operaciones previas tengan éxito, el programa permite los tres recorridos principales que se muestran a continuación:

| Camino | Secuencia | Probabilidad teórica con los parámetros usados |
|---|---|---:|
| Cancelación | Crear → arribar → cancelar | 15 % |
| Finalización | Crear → arribar → generar QR en M8 → iniciar → completar | 68 % = 85 % × 80 % |
| Finalización con lectura | Camino anterior → consultar viaje → consultar historial | 17 % = 85 % × 20 % |

Los porcentajes de la tabla expresan probabilidades del diseño. La distribución observada puede variar por el azar y por los fallos que terminan anticipadamente una iteración. El escenario introduce también variaciones en los datos: selecciona AUTO o MOTO con una proporción de 70/30 %, modifica las pausas y la distancia, y genera identidades de prueba en cada iteración de los modos empleados. Las coordenadas, en cambio, permanecen fijas.

Para distribuir las solicitudes de creación se utiliza, además, un conjunto de tokens SYSTEM. Esta decisión forma parte de las condiciones de la prueba y debe tenerse en cuenta al analizar los límites que cada servicio aplica por identidad.

La diferencia entre usuarios, iteraciones y solicitudes se ve en la corrida Azure de **100 VUs de G5, que produjo 29 147 solicitudes y 5951 iteraciones**. En G12, el mismo nivel de concurrencia produjo **29 280 solicitudes y 5876 iteraciones**. Por eso, la denominación “100 VUs” indica la concurrencia objetivo durante el régimen; el volumen de solicitudes y viajes depende de cuántas veces pueda repetirse el flujo durante ese período.

### 2.2. Duración y alcance de las métricas

Cada corrida Azure tuvo 1 minuto de subida, 3 minutos de régimen y 20 segundos de bajada. Al reducir la cantidad de usuarios, el escenario permite un período de gracia para terminar las iteraciones en curso, por lo que la duración efectiva puede exceder los 4 min 20 s nominales. Se realizó una corrida por combinación de grupo y carga, y sus resúmenes abarcan toda la ejecución, incluidas las rampas. Esta ventana es relevante porque los valores globales no describen exclusivamente los tres minutos de régimen.

El alcance de las solicitudes también condiciona la lectura. Las métricas `http_reqs`, `http_req_duration` y `http_req_failed` incluyen las llamadas directas de k6 a **M6 y a M8**. En cambio, la validación interna M6 → M8 queda incluida en el tiempo de respuesta de M6 y no se cuenta como otra solicitud directa del generador.

Sobre ese conjunto de solicitudes se calcula el p95: aproximadamente el 95 % duró ese valor o menos. Por tratarse de tiempos HTTP individuales, este percentil no expresa la duración del ciclo completo del viaje ni equivale a los percentiles del servicio M6, de una transición o de PostgreSQL. Además, mezcla endpoints y resultados; si la carga provoca más respuestas rápidas de error o interrumpe algunos recorridos, también cambia la composición del conjunto medido.

Algo similar ocurre con `req/s`, que cuenta las solicitudes observadas por segundo, incluidas las fallidas. Su aumento debe contrastarse con los viajes completados para determinar si hubo más trabajo útil. Para medir los fallos HTTP se utiliza `http_req_failed.value`, cuyo alcance difiere del de los checks funcionales y las iteraciones abortadas. Tampoco basta contar las respuestas 5xx, porque pueden existir otros fallos, como errores de transporte o ciertos 4xx.

## 3. Entornos y versiones

Una vez definido el escenario, corresponde precisar dónde se ejecutó. La serie de Azure constituye la evidencia principal para ambos grupos, mientras que la del servidor propio amplía el análisis de G5. Las diferencias que resume la tabla deben tenerse presentes antes de comparar sus resultados.

| Aspecto | Serie principal: Azure | Serie complementaria: servidor propio |
|---|---|---|
| Implementaciones medidas | G5 y G12, en corridas sucesivas | G5 |
| Máquina de aplicación | East US 2, B4ms, 4 vCPU, 16 GB RAM, SSD 64 GB | Ubuntu/Linux 5.15, 16 CPU, 54 GiB RAM según `entorno.txt` |
| Generador | Otra VM, D2s_v3, 2 vCPU, 8 GB; misma VNet, tráfico privado | Contenedor en el mismo servidor que la aplicación |
| Versión k6 registrada | 2.4.0 en la bitácora de despliegue | Imagen `grafana/k6:0.54.0` |
| Convivencia | G5, G12, M8, sus dependencias y observabilidad en `vm-app` | M6, M8, otros módulos, observabilidad y carga ajena al experimento |
| Datos entre corridas | Conservados; sin reset | `RESET=restart`: reinicia contenedores, conserva datos; pausa de 60 s |
| QR | M8 real | M8 real |
| Reloj | Sin incidencia registrada en la fuente citada | `NTPSynchronized: no`; complica correlación con el navegador |

Para vincular las mediciones con el código ejecutado, se registraron las siguientes imágenes principales:

- G5: `ghcr.io/frre-ds/m6-viajes:sha-2df04db`.
- G12, Azure: `ghcr.io/frre-ds/m6-viajes-g12:sha-37db0f6`.
- M8: `ghcr.io/frre-ds/2026-10-tpi-backend:sha-4f0aff12e6b0900d63285451fea6e2e6d0bf3b1f`.

En Azure, G5 utilizó tokens HS256 de desarrollo y G12, autenticación demo; por ello, estas mediciones no permiten evaluar el costo de una autenticación posterior con Keycloak. También se trabajó con datos sintéticos y APIs publicadas por HTTP sin TLS, condiciones que delimitan la representatividad del entorno respecto de una configuración de producción.

La infraestructura estuvo condicionada por una cuota regional de 6 vCPU en Azure, que limitó la selección de tamaños de las máquinas. Para esa configuración se registró un costo aproximado de USD 0,29/h entre VMs, discos e IPs. Se trata de la estimación documentada, sin comprobación de facturación en este informe.

Fuentes: [entorno cloud](entorno-cloud.md), [bitácora Azure](../bitacora/2026-11-28-despliegue-azure.md), [compose](../deploy/azure/compose.yml), [lanzador Azure](../k6/correr-azure.sh) y [entorno complementario registrado](../resultados/resultados-server/integrado/serie-20261128-205236/entorno.txt).

## 4. Resultados de Azure

### 4.1. Solicitudes HTTP

La primera comparación reúne el volumen de solicitudes, sus tiempos de respuesta y la proporción de fallos. Los percentiles se expresan en **segundos**, las tasas se redondean a un decimal y los porcentajes a dos. Cada fila enlaza el JSON de origen para que sus valores puedan comprobarse.

| Grupo / JSON | VUs | Solicitudes | p50 (s) | p95 (s) | p99 (s) | req/s | Fallas HTTP |
|---|---:|---:|---:|---:|---:|---:|---:|
| [G5](../resultados/grupo5/50vu/resumen-grupo5-50vu-20261128-230030.json) | 50 | 23 903 | 0,031 | 1,184 | 1,524 | 91,8 | 0,00 % |
| [G5](../resultados/grupo5/100vu/resumen-grupo5-100vu-20261128-230612.json) | 100 | 29 147 | 0,129 | 2,765 | 3,120 | 111,5 | 1,52 % |
| [G5](../resultados/grupo5/500vu/resumen-grupo5-500vu-20261128-231108.json) | 500 | 33 291 | 0,070 | 3,136 | 55,916 | 121,7 | 21,68 % |
| [G5](../resultados/grupo5/1000vu/resumen-grupo5-1000vu-20261128-231646.json) | 1000 | 43 338 | 0,059 | 3,225 | 57,966 | 157,7 | 23,08 % |
| [G12](../resultados/grupo12/50vu/resumen-grupo12-50vu-20261128-232216.json) | 50 | 25 500 | 0,038 | 0,984 | 1,289 | 97,9 | 0,00 % |
| [G12](../resultados/grupo12/100vu/resumen-grupo12-100vu-20261128-232729.json) | 100 | 29 280 | 0,135 | 2,609 | 3,204 | 112,1 | 0,65 % |
| [G12](../resultados/grupo12/500vu/resumen-grupo12-500vu-20261128-233242.json) | 500 | 33 862 | 0,057 | 6,207 | 56,415 | 124,0 | 4,96 % |
| [G12](../resultados/grupo12/1000vu/resumen-grupo12-1000vu-20261128-233809.json) | 1000 | 44 124 | 0,086 | 26,688 | 52,820 | 160,5 | 10,93 % |

La siguiente figura resume el p95 de las ocho corridas. La escala vertical comienza en cero y cada par de barras corresponde a un nivel de usuarios virtuales; los valores se redondearon a dos decimales únicamente para la visualización.

![Latencia p95 de G5 y G12 según la cantidad de VUs](../presentacion/latencia-p95-por-vus.png)

### 4.2. Resultado funcional observado por k6

Para relacionar la actividad HTTP con el propósito del módulo, la siguiente tabla presenta los viajes que k6 observó como completados o cancelados. Estos contadores se incrementan al recibir la respuesta de éxito esperada en cada operación, por lo que reflejan la perspectiva del generador. Su comparación con las iteraciones ayuda a identificar los recorridos que terminaron antes por un fallo, aunque no sustituye una consulta independiente a la base de datos.

| Grupo | VUs | Iteraciones | Completados | Cancelados |
|---|---:|---:|---:|---:|
| G5 | 50 | 4 709 | 4 032 | 677 |
| G5 | 100 | 5 951 | 4 596 | 911 |
| G5 | 500 | 8 906 | 329 | 1 360 |
| G5 | 1000 | 12 192 | 251 | 1 937 |
| G12 | 50 | 5 064 | 4 288 | 776 |
| G12 | 100 | 5 876 | 4 784 | 901 |
| G12 | 500 | 7 328 | 4 544 | 1 105 |
| G12 | 1000 | 10 653 | 4 193 | 1 637 |

En G5, el fuerte descenso de finalizaciones en 500 y 1000 VUs coincide con el aumento de errores de la tabla anterior. Las cancelaciones siguen un recorrido más corto, que evita generar y validar el QR y ejecutar la finalización; por esa razón, su comportamiento no representa el costo del ciclo completo. La lectura conjunta de ambos tipos de resultado permite reconocer una pérdida de trabajo útil que quedaría oculta si solo se observaran las solicitudes por segundo.

### 4.3. Recursos registrados

El comportamiento funcional se analiza junto con el consumo de recursos registrado en la [comparativa conservada](../resultados/comparativa.md). Sus valores se reproducen con la precisión original, ya que no se recalcularon los agregados de aplicación desde una serie cruda completa. También se mantiene la abreviatura “med/pico” de la fuente: su definición exacta no está documentada y, por ello, no se interpreta como media o mediana. En todos los casos, la CPU y la memoria de `vm-app` corresponden al entorno compartido, lo que impide atribuirlas exclusivamente al proceso M6.

| Grupo | VUs | CPU app (med/pico, %) | Memoria app (med/pico, GB) | CPU generador (med/pico, %) |
|---|---:|---|---|---|
| G5 | 50 | 40 / 60 | 2,7 / 3,5 | 5,5 / 7 |
| G5 | 100 | 54 / 69 | 4,3 / 5,3 | 5,7 / 7 |
| G5 | 500 | 64 / 71 | 5,9 / 6,7 | 8,2 / 43 |
| G5 | 1000 | 65 / 77 | 7,6 / 8,9 | 11,1 / 23 |
| G12 | 50 | 62 / 76 | 8,8 / 9,3 | 5,5 / 7 |
| G12 | 100 | 63 / 76 | 9,7 / 10,4 | 5,8 / 7 |
| G12 | 500 | 69 / 78 | 10,9 / 11,7 | 7,2 / 14 |
| G12 | 1000 | 69 / 86 | 12,0 / 12,7 | 9,0 / 20 |

Los registros de CPU no muestran saturación global del generador Azure, aunque por sí solos no descartan límites de red, sockets o CPU por hilo. En cuanto a la memoria de la aplicación, la bitácora informa hasta 10,6 GB en Jaeger frente a 86–180 MB en los servicios M6. Esa distribución indica que el crecimiento total debe analizarse considerando el peso de la observabilidad. Como respuesta, se aplicó un límite de 2 GB a Jaeger después de la serie. Su efecto no forma parte de las mediciones aquí analizadas.

### 4.4. Interpretación

La corrida de **50 VUs** ofrece una línea base en la que ambas implementaciones completan operaciones sin fallas HTTP registradas. Al subir a **100 VUs**, las tasas de error siguen por debajo del 5 %, pero el p95 ya supera la referencia interna de 1,5 s. Esto muestra que la degradación de latencia se vuelve visible antes de alcanzar tasas de fallo elevadas.

Con **500 y 1000 VUs**, el problema se profundiza: los percentiles más altos se acercan al timeout de 60 s y una proporción mayor de solicitudes termina en fallo. En ese punto, las implementaciones presentan resultados diferentes. G5 completa muchos menos viajes, mientras que G12 conserva más finalizaciones a costa de un p95 mayor en 1000 VUs. Las tasas HTTP de aproximadamente 158–160 req/s deben interpretarse junto con esa diferencia, porque incluyen trabajo fallido y una combinación de recorridos que cambia con la carga.

Los registros de timeouts de M8 y actividad elevada del event loop ofrecen indicios para investigar las causas. Sin embargo, los datos disponibles todavía no permiten separar el efecto de cada componente. Para avanzar de esa observación a una explicación causal sería necesario repetir las corridas, aislar componentes o modificar una variable por vez. Con la evidencia actual, las conclusiones más firmes son la degradación observada y su impacto en los viajes completados.

## 5. Tres métricas propias del módulo y observabilidad

Las mediciones de k6 describen lo que ve el generador. Para relacionarlas con las operaciones que ocurren dentro de M6, se instrumentaron tres métricas propias del módulo. Cada una aporta una perspectiva distinta del mismo flujo: qué cambios de estado se confirman, qué viajes se cancelan y cuánto tarda cada operación.

| Métrica instrumentada | Qué mide y unidad | Utilidad y lectura correcta | Evidencia |
|---|---|---|---|
| `m6_trip_transitions` | Contador de transiciones confirmadas; exportado como `m6_trip_transitions_total` | Flujo por estado destino y actor. Una creación usa `from=NONE`; varias transiciones pertenecen a un mismo viaje | [Convención](convencion-metricas.md), [captura G5](../bitacora/evidencias/2026-11-28-local/2026-11-28-dashboard-g5.png), [captura G12](../bitacora/evidencias/2026-11-28-local/2026-11-28-dashboard-g12.png) |
| `m6_trip_cancellations` | Contador de cancelaciones confirmadas por actor/motivo; sufijo `_total` en Prometheus | Permite identificar interrupciones. La tasa derivada usa las creaciones como denominador, en la misma ventana y grupo | [Validación local](../bitacora/2026-11-20-validacion-metricas-g5.md), [evidencia de carga Azure](../bitacora/evidencias/2026-11-28-azure/grafana-azure.png) |
| `m6_transition_duration` | Histograma en segundos por acción y resultado | Duración de ejecutar una operación; `start` incluye validación de QR. No mide la duración física del viaje | [Convención](convencion-metricas.md), [dashboard](../dashboards/m6-observabilidad.json), [capturas durante la serie complementaria](../bitacora/evidencias/2026-11-28-server-quitex/evidencias.pdf) |

Para consultar las dos implementaciones en un mismo dashboard, se utilizan los atributos `service.name` (`m6-grupo5`, `m6-grupo12`) y `grupo`. La convención también limita la cardinalidad al evitar identificadores de viajes como etiquetas, de modo que el número de series no crezca con cada viaje. Durante la integración surgió un conflicto al exportar familias con el mismo nombre desde ambos servicios, que se resolvió normalizando sus descripciones en el Collector.

La correspondencia entre operaciones y telemetría se comprobó primero en una validación local. El registro del 20/11 mostró 9 creaciones, 5 finalizaciones y 4 cancelaciones acumuladas, junto con logs y enlaces a trazas. Luego, la [validación del 28/11](../bitacora/evidencias/2026-11-28-local/README.md) amplió la evidencia a ambos servicios y a recorridos con M8 real. Estos registros respaldan el funcionamiento de la instrumentación, aunque sus conteos pertenecen a esas validaciones y deben mantenerse separados de los resultados Azure.

En las capturas de la serie complementaria se documentaron tasas de cancelación de 14,1 % y 15,0 %, compatibles con el diseño probabilístico del escenario en las ventanas analizadas. Para Azure se conservan capturas y la configuración del dashboard; no se cuenta con una tabla exportada de las tres métricas para cada uno de los ocho escalones. Por ello, las capturas respaldan las observaciones visuales y los JSON de k6 respaldan los resultados HTTP cuantitativos por corrida.

### Evidencia visual de la duración de operaciones

La revisión visual del [PDF de capturas del servidor propio](../bitacora/evidencias/2026-11-28-server-quitex/evidencias.pdf) confirmó que la tercera métrica ya cuenta con evidencia durante la carga de G5. En la página 3, antes del encabezado «500 VUs», aparecen los paneles de duración correspondientes al bloque de 100 VUs. En la página 5 continúa el bloque de 1000 VUs con «Duración de las operaciones: p95 por acción» y «Duración por acción: p50 / p99». La siguiente imagen reproduce esa página, sin modificar sus valores.

![Métricas del módulo durante la serie complementaria de G5, página 5 del PDF original](../bitacora/evidencias/2026-11-28-server-quitex/metricas-carga-pagina-5.png)

*Evidencia de la serie complementaria del servidor propio: junto con las transiciones y cancelaciones se observan datos de duración por acción. Las capturas usan ventanas amplias que incluyen actividad previa, de modo que sus agregados de leyenda no deben interpretarse como percentiles globales exclusivos de un escalón. Esta evidencia corresponde a G5 en el servidor propio y no reemplaza una captura de G12 o de Azure.*

La evidencia de duración por acción presentada corresponde al servidor propio. Para interpretar cualquier vista histórica de Azure, el filtro de servicio y el intervalo temporal deben identificar la corrida, porque la variable de k6 por sí sola no aísla las series de M6. Esta distinción preserva la procedencia de cada captura.

![Dashboard M6 en Azure durante las pruebas](../bitacora/evidencias/2026-11-28-azure/grafana-azure.png)

*Captura conservada del entorno Azure con los selectores Servicio y Corrida en “All”. Se ven los paneles de transiciones y cancelaciones; el panel de duración de operaciones no aparece en esta imagen. La evidencia de duración durante la carga procede de G5 en el servidor propio. Esta captura ilustra el dashboard y no sustituye los resúmenes por carga.*

## 6. Serie complementaria: G5 en servidor propio

La serie `serie-20261128-205236` permite examinar el comportamiento de G5 en otro entorno, manteniendo el flujo de M6/M8. Sin embargo, cambian la infraestructura, la ubicación del generador, la versión de k6 y el estado compartido. Por esa razón, sus resultados se presentan por separado y se utilizan para ampliar el diagnóstico, sin atribuir las diferencias con Azure a una única variable.

| VUs / JSON | Solicitudes | p50 (s) | p95 (s) | p99 (s) | req/s | Fallas HTTP | Completados |
|---|---:|---:|---:|---:|---:|---:|---:|
| [50](../resultados/resultados-server/integrado/serie-20261128-205236/resumen-50vu.json) | 25 564 | 0,127 | 0,628 | 0,850 | 98,1 | 0,00 % | 4 325 |
| [100](../resultados/resultados-server/integrado/serie-20261128-205236/resumen-100vu.json) | 31 475 | 0,310 | 1,496 | 2,023 | 120,3 | 0,22 % | 5 286 |
| [500](../resultados/resultados-server/integrado/serie-20261128-205236/resumen-500vu.json) | 44 991 | 2,161 | 4,565 | 5,270 | 172,1 | 0,46 % | 7 433 |
| [1000](../resultados/resultados-server/integrado/serie-20261128-205236/resumen-1000vu.json) | 43 707 | 5,241 | 9,005 | 10,225 | 163,5 | 1,31 % | 6 850 |

En esta serie, el p95 de 100 VUs fue **1496,36 ms**, apenas por debajo del umbral de 1500 ms. Conviene conservar esa precisión al interpretarlo, porque el redondeo a 1,50 s oculta que la referencia todavía se cumplió. Al pasar a 500 y 1000 VUs, en cambio, el umbral se excede con claridad. Entre esos dos últimos escalones, el p95 casi se duplica, mientras el throughput baja de 172,1 a 163,5 req/s y las finalizaciones descienden de 7433 a 6850. La concurrencia adicional, por lo tanto, no se traduce en más viajes completados durante la corrida.

Para los mismos cuatro escalones, la [comparativa del servidor](../resultados/resultados-server/integrado/serie-20261128-205236/comparativa.md) informa CPU total med/pico de 30/37, 31/39, 35/46 y 34/45 %, y memoria del stack de 2,5/3,4, 2,7/3,8, 3,3/4,5 y 3,5/4,8 GB. Estas cifras deben distinguirse de las obtenidas con `docker stats`, donde 100 % representa un núcleo. Así, el pico de k6 de 101 % no indica que se haya agotado la CPU de todo el servidor. Aun así, disponer de capacidad global libre no descarta una restricción de un solo hilo ni la competencia por recursos compartidos.

### Diagnóstico mediante una traza

Para investigar dónde se acumulaba la espera, se examinó una solicitud `POST /trips/:tripId/start` de 3,08 s durante la carga de 1000 VUs. La [bitácora del servidor](../bitacora/2026-11-28-serie-k6-entorno-integrado-servidor.md) documenta la siguiente distribución del tiempo en su traza:

| Componente observado | Tiempo aproximado |
|---|---:|
| Tres esperas `pg-pool.connect` | 1,63 + 0,59 + 0,42 = 2,64 s |
| Validación en M8 | 0,42 s |
| Consultas SQL y operaciones Redis | Milisegundos por operación |

En esta solicitud, aproximadamente el 86 % del tiempo transcurrió esperando conexiones. El hallazgo ayuda a entender por qué unas consultas SQL breves pueden coexistir con una respuesta HTTP lenta: la demora se acumula antes de ejecutar esas consultas. Dado que el pool de G5 estaba registrado con un máximo de 10 conexiones, su capacidad aparece como una posible limitación que merece investigarse.

Para comprobar esa hipótesis, primero deben revisarse más trazas y la capacidad de PostgreSQL, que se comparte con otros componentes. Después podría evaluarse un cambio controlado en el tamaño del pool. Hasta el momento no se realizó ese experimento, por lo que no puede darse por demostrado que ampliarlo resolvería la degradación.

La misma cautela se aplica a los errores 503: es necesario correlacionarlos con los logs para distinguir problemas del pool, de M8 u otras causas. Por otra parte, RabbitMQ registró consumo alto incluso sin carga. Ese comportamiento previo impide atribuir automáticamente todo su consumo al escenario y requiere una investigación específica.

## 7. Calidad de los datos y límites del análisis

Las observaciones anteriores permiten reconocer problemas y orientar el diagnóstico, pero su alcance depende de cómo se obtuvieron los datos. La siguiente tabla reúne las restricciones que deben acompañar cualquier conclusión sobre capacidad o comparación entre implementaciones.

| Limitación | Consecuencia para las conclusiones |
|---|---|
| Una corrida por combinación | No hay estimación de variabilidad ni intervalos de confianza entre ejecuciones |
| Bases y telemetría acumuladas; orden fijo | Cada escalón arranca con un estado diferente; el efecto del orden no está separado del de la carga |
| Servicios y observabilidad comparten recursos | No se ha medido la capacidad aislada de cada implementación |
| Métricas HTTP globales incluyen M8 y caminos distintos | El p95 y los errores globales describen el escenario completo; no se desagregaron por endpoint y resultado |
| Generador local al servidor complementario | Puede competir con la aplicación; la CPU global baja no elimina ese factor |
| Reloj del servidor sin sincronización | Debilita la correlación temporal entre dashboard, logs y corridas; no se corrige retroactivamente |
| Autenticación de desarrollo y tráfico sin TLS | No representa el costo ni la configuración de seguridad de producción |
| Cambios posteriores en el despliegue Azure | Límite de Jaeger y proxy de Swagger posteriores; el compose actual no reproduce exactamente el estado medido |
| Contratos y ramas originales evolucionaron | Resultados aplicables a las imágenes registradas; nuevas funcionalidades necesitan nueva validación |
| Módulos auxiliares levantados sin recorrido de carga | No demuestra un E2E de toda la plataforma de viajes |
| Agregados de recursos y capturas | Menor capacidad de recalcular que los JSON HTTP; “med” se conserva como abreviatura de la fuente sin asignarle una definición no documentada |

### Lectura del panel de errores

Además de las restricciones del experimento, se detectó una diferencia entre las fuentes que afecta la presentación de los errores. Según la bitácora complementaria, el panel “Errores y viajes durante la prueba” muestra una media de fallos de **33,6 %** en 1000 VUs y **9,9 %** en 100 VUs, frente a **1,31 %** y **0,22 %** en los respectivos resúmenes k6. La tarjeta de 5xx también puede mostrar 0 % después de la carga, aunque durante la ejecución se hayan registrado respuestas 503.

La revisión de la configuración realizada el 30/11 identificó que el panel aplica `avg by (testid)` a `k6_http_req_failed_rate`: promedia porcentajes de distintas series sin ponderarlos por la cantidad de solicitudes. Ese cálculo no representa necesariamente el porcentaje global de fallos, ya que k6 exporta sus métricas `Rate` como gauges, según su [documentación de Prometheus remote write](https://grafana.com/docs/k6/latest/results-output/real-time/prometheus-remote-write/). La consulta explica el riesgo de interpretación, aunque reproducir exactamente los valores históricos requiere revisar las series originales y sus etiquetas.

Por ese motivo, el informe conserva los JSON como fuente de la tasa global. En la serie complementaria de 100 VUs hubo 70 fallos entre 31 475 solicitudes, equivalentes a 0,22 %; en 1000 VUs fueron 571 entre 43 707, equivalentes a 1,31 %. La tarjeta de 5xx tiene otra limitación: calcula tasas del servidor en una ventana de un minuto y muestra el último valor no nulo, de modo que un cero posterior no resume la corrida. Su alcance tampoco coincide con todas las llamadas de k6 a M6 y M8.

El [registro de revisión](../bitacora/evidencias/2026-11-30-revision-entrega/README.md) conserva este diagnóstico. El dashboard mantiene su consulta original y, por ese motivo, este informe utiliza los resúmenes verificados para los porcentajes globales. La comparación de latencias exige un cuidado similar, porque promediar percentiles de distintas ventanas no produce el percentil global de una corrida.

## 8. Mejoras recomendadas y forma de comprobarlas

Las recomendaciones se desprenden de los problemas observados y de las limitaciones de la evidencia. Cada propuesta indica cómo evaluar su resultado en una evolución del proyecto, sin atribuir a las corridas actuales efectos que todavía no se midieron.

| Prioridad | Acción propuesta | Evidencia esperada para evaluar el resultado |
|---|---|---|
| Calidad del dashboard | Calcular errores sobre el mismo universo de solicitudes y ventana que los JSON; conservar las etiquetas de cada serie | Porcentaje explicable entre fuentes para una corrida conocida |
| Trazabilidad de futuras corridas | Conservar capturas/exportaciones por grupo y carga, junto con versiones, configuración efectiva e intervalos | Comparación reproducible entre los resúmenes y el dashboard |
| Próximo experimento | Repetir escalones con estado inicial controlado, versiones fijas y generador separado; conservar una serie acumulativa como caso distinto | Variabilidad entre corridas y comparación sin mezclar diseños |
| Diagnóstico M6 | Revisar varias trazas lentas de inicio, creación y finalización; correlacionar 503 con logs y esperas del pool | Distribución de causas por operación, no solo un ejemplo |
| Experimento de pool | Acordar con G5 parametrizar y variar el tamaño del pool dentro del límite de PostgreSQL compartido | Cambio en espera, latencia, finalizaciones y errores manteniendo las demás condiciones |
| Diagnóstico M8 | Separar generación y validación QR; medir la dependencia y probar capacidad/timeout de forma controlada | Atribución de fallos y tiempos a cada llamada; evitar aumentar el timeout sin medir sus efectos |
| Infraestructura | Medir impacto de limitar o separar observabilidad y de distribuir procesos/réplicas | Misma carga con menor contención y sin pérdida de telemetría necesaria |
| Integración y seguridad | Acordar contratos de eventos y repetir con autenticación final y TLS cuando estén integrados | E2E y carga sobre la configuración que se vaya a usar realmente |

La tabla reúne hipótesis y acciones de mejora, no resultados atribuidos a las pruebas del 28/11. En el caso de Jaeger, el límite de memoria se aplicó después de la serie Azure y su efecto queda fuera de estas mediciones.

## 9. Conclusión

El trabajo permitió medir las dos implementaciones de M6 en Azure con los cuatro niveles de carga solicitados y relacionar sus resultados con la observabilidad y la automatización incorporadas en los repositorios originales. Esa combinación de herramientas y evidencias hizo visible cómo el aumento de concurrencia afecta las latencias, los errores y la cantidad de viajes completados. La serie del servidor propio amplió el análisis al mostrar, en una traza concreta, el peso de la espera por conexiones y abrir nuevas preguntas sobre la distribución de recursos.

El alcance de esas conclusiones sigue ligado a las versiones y los entornos documentados. Como hubo una sola corrida por combinación y varias condiciones compartidas, todavía no es posible establecer una capacidad máxima general de M6, atribuir toda la degradación a un componente o declarar equivalencia entre implementaciones. Los resultados sí ofrecen una base concreta para acordar con Desarrollo los próximos experimentos y evaluar mejoras con criterios comparables.

Los aportes y las conclusiones se revisaron con el equipo el 30/11. La [entrega técnica](entrega-final.md) vincula las versiones de servicio, las propuestas, los PRs y la autorización para ejecutar con M8 real. Este informe, por su parte, conserva las condiciones de cada entorno y utiliza los JSON de k6 para las tasas globales, de modo que la interpretación no dependa de un panel cuya agregación tiene otro alcance. Las tres métricas propias muestran las operaciones internas del módulo; su evidencia visual se identifica por entorno y no se presenta como una medición intercambiable entre Azure y el servidor propio. Con esas distinciones, los resultados ofrecen una base verificable para explicar el comportamiento observado y orientar los siguientes experimentos.
