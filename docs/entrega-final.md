# Entrega final · M6: Viajes y Ciclo de Vida

**DevOps · UTN FRRe · 2026 · Grupo 8** · **Versión:** 1.0, 30/11/2026.

**Alcance:** implementaciones de M6 de los grupos de Desarrollo 5 y 12.
**Alcance documental:** resultados del 28/11/2026 y documentación incorporada hasta el 30/11/2026; las imágenes de servicio medidas se identifican en la sección 3.

Este documento reúne el trabajo realizado sobre M6 y permite seguir su evolución desde el relevamiento inicial hasta las pruebas de carga. Para ello, presenta una síntesis de los resultados y organiza los enlaces a los cambios, las configuraciones y las evidencias de cada hito. Se complementa con el [informe final de resultados](informe-final.md), donde se desarrollan las mediciones y sus limitaciones. Ambos documentos responden al apartado “Entrega final y coloquio conjunto” de la [consigna oficial del TPI](https://docs.google.com/document/d/1mScU5ACgixtbmfZBUc9zhQpp0omj73Q8TBXD0pNfNaA/edit?tab=t.0).

## 1. Síntesis ejecutiva de M6

M6 administra el ciclo de vida de los viajes: desde su creación y el arribo del conductor hasta el inicio con verificación de QR, la finalización o la cancelación. También permite consultar el historial de estas operaciones. Sobre las dos implementaciones existentes, el trabajo DevOps se concentró en incorporar observabilidad y controles automáticos, y en evaluar cómo respondían los servicios al aumentar la carga.

Para observar ese comportamiento, se integró instrumentación OpenTelemetry en los repositorios originales y se construyó un dashboard común con filtros por grupo. Sus tres métricas del dominio permiten seguir las transiciones de estado, las cancelaciones y la duración de las operaciones. A su vez, el stack compuesto por Collector, Prometheus, Grafana, Loki y Jaeger permite relacionar esas mediciones con los logs y las trazas de una solicitud concreta.

La verificación del código se abordó mediante los pipelines de ambos grupos, que ejecutan controles de tipos, pruebas y análisis SAST. El control adoptado tiene distinto alcance en cada implementación: G12 bloquea el pipeline ante hallazgos altos o críticos de Semgrep, mientras que G5 integró el análisis en modo informativo. Las ejecuciones y sus reportes se reúnen en la sección 4.

Con la instrumentación disponible, se ejecutaron en Azure los cuatro niveles de carga exigidos —50, 100, 500 y 1000 VUs— para cada implementación. Para ello se utilizaron dos máquinas virtuales (VM): una alojó los servicios y la otra ejecutó k6, la herramienta que simula usuarios y envía las solicitudes de prueba. Esta separación evita que la generación de carga compita directamente por la CPU y la memoria asignadas a los servicios. También se utilizó la implementación real de M8 del Grupo 10, el módulo de Notificaciones, Documentos y Soporte que, en este recorrido, genera y valida los códigos QR necesarios para iniciar el viaje.

Aunque en 50 VUs ambas corridas registraron cero fallas HTTP, al aumentar la concurrencia crecieron las latencias y los errores: en 1000 VUs, G5 registró 23,08 % de fallas y G12, 10,93 %. Estos porcentajes incluyen todas las solicitudes directas del escenario, también las dirigidas a M8, por lo que deben interpretarse dentro de ese alcance. La degradación observada forma parte del análisis solicitado por la consigna, que no exige sostener 1000 VUs sin errores.

Como evidencia complementaria, se conserva una serie de G5 ejecutada en un servidor propio independiente de Azure. Según la bitácora, este segundo entorno contaba con 16 CPU y aproximadamente 54 GB de RAM, y alojaba tanto los servicios como el generador k6 en la misma máquina. Allí hubo menos errores, aunque el p95 llegó a 9,005 s en 1000 VUs. La revisión de una traza lenta permitió identificar una espera importante por conexiones a PostgreSQL y abrió una línea de investigación sobre el pool. Sin embargo, las diferencias de infraestructura y metodología entre ambas series impiden atribuir la reducción de errores a una sola causa.

En conjunto, el trabajo reúne instrumentación y CI integrados, evidencia de operaciones reales y resultados de ocho corridas cloud y cuatro complementarias. La bitácora registra las propuestas de carga, su implementación en los repositorios originales y la autorización de G5 y G12 para ejecutar la serie con M8 real. La duración de las operaciones durante la carga de G5 se observa en las capturas del servidor propio. Para las tasas globales de error se utilizan los resúmenes de k6, ya que el panel de Grafana aplica una agregación diferente. El informe explica esa diferencia y la sección 7 delimita el alcance de la evidencia presentada.

## 2. Equipo y colaboración

El trabajo se distribuyó entre instrumentación, dashboard, CI y pruebas de carga, con la coordinación y la interpretación de resultados como responsabilidades compartidas. La siguiente tabla reúne los nombres y aportes del equipo, revisados el 30/11/2026.

| Integrante | Responsabilidad registrada | Evidencia principal |
|---|---|---|
| Celeste Martin Rodich           | Instrumentación OpenTelemetry; también montaje y serie del servidor propio | [Instrumentación inicial](../bitacora/2026-11-13-observabilidad-local-y-telemetria-g5.md), [serie complementaria](../bitacora/2026-11-28-serie-k6-entorno-integrado-servidor.md) |
| Philippe Maurel Garcete    | Dashboard, métricas del módulo y validación | [Validación de métricas](../bitacora/2026-11-20-validacion-metricas-g5.md), [dashboard](../dashboards/m6-observabilidad.json) |
| Franco Sanchez | CI, reportes, SAST y coordinación de Quality Gates | [Bitácora de CI](../bitacora/2026-11-25-ci-g12-g05.md) |
| Mariano Insaurralde | Propuestas de carga, soporte de imagen/arranque de G12, infraestructura Azure y análisis conjunto de carga | [Propuestas e implementación k6](../bitacora/2026-11-27-implementacion-k6-g05-g12.md), [despliegue y serie Azure](../bitacora/2026-11-28-despliegue-azure.md) |
| Lautaro Robales | Escenarios k6, runners locales y workflows manuales en G5/G12; ejecución y análisis conjunto de carga | [Implementación k6](../bitacora/2026-11-27-implementacion-k6-g05-g12.md), [despliegue y serie Azure](../bitacora/2026-11-28-despliegue-azure.md) |
| Todo el equipo | Coordinación, integración, interpretación y defensa | [Bitácora](../bitacora/README.md) y validación de estos documentos |

La coordinación con Desarrollo se realizó a través de WhatsApp y de la revisión de PRs. La [bitácora de implementación](../bitacora/2026-11-27-implementacion-k6-g05-g12.md) registra la integración de las propuestas de carga en G5 y G12, así como los PRs que incorporaron su implementación. Además, la entrada del 28/11 del [registro general](../README.md) deja constancia de la autorización de ambos grupos para ejecutar la serie contra las APIs con M8 real. En conjunto, esas referencias permiten reconstruir las decisiones documentadas y el trabajo de cada integrante.

## 3. Repositorios, arquitectura y alcance de integración

Las implementaciones funcionales de M6 están en los repositorios de Desarrollo. Este repositorio, OpsBoard, reúne las configuraciones y evidencias del trabajo DevOps. A estos componentes se suma M8, cuya participación permite recorrer el inicio del viaje con un QR real.

| Componente | Repositorio / rama de referencia | Función |
|---|---|---|
| Seguimiento DevOps | [OpsBoard](https://github.com/universoparalelo/opsboard-tpi-devops), `main` | Configuraciones, bitácora, carga y resultados |
| M6 de G5 | [2026-05-TPI](https://github.com/FRRe-DS/2026-05-TPI), `main` | NestJS/TypeScript, PostgreSQL, RabbitMQ y Redis |
| M6 de G12 | [2026-12-TPI](https://github.com/FRRe-DS/2026-12-TPI), `m6/base-de-datos` | Node/TypeScript, Prisma y PostgreSQL; el código reciente también incorpora mensajería |
| Dependencia QR | [2026-10-TPI](https://github.com/FRRe-DS/2026-10-TPI) | M8 real usado para generar y validar QR |

Durante las pruebas, k6 invoca a M6 con los roles de sistema, conductor y cliente. Cuando el recorrido continúa hacia la finalización, primero genera un QR mediante M8; luego, al recibir la solicitud de inicio, M6 consulta ese mismo servicio para validarlo. A medida que avanza el viaje, M6 persiste los cambios de estado y emite telemetría al Collector. Esa información se consulta desde Grafana, que reúne las métricas de Prometheus, los logs de Loki y los enlaces a las trazas de Jaeger. El detalle de esta organización se conserva en la [arquitectura](arquitectura.md) y el [compose de Azure](../deploy/azure/compose.yml).

El alcance de la prueba queda definido por ese recorrido. Como k6 asume el papel del cliente que solicita la creación del viaje, el escenario no ejercita el despacho real de M5 ni los pagos de M7. En el servidor complementario también se levantaron otros módulos, aunque las solicitudes de carga recorrieron M6 y M8. Por lo tanto, la evidencia obtenida acredita la integración de estos servicios dentro del flujo probado.

El 30/11 se incorporó un [esquema SQL de M7](../despliegue/modulos/m7/schema.sql), con tablas de tarifas, pagos y liquidaciones. Este archivo es un avance de preparación de la base de datos; su incorporación posterior no modifica el alcance de las corridas del 28/11 ni acredita, por sí sola, un despliegue operativo o pruebas de pagos.

### Contratos y versiones

Las interfaces pueden consultarse en los contratos HTTP de [G5](https://github.com/FRRe-DS/2026-05-TPI/blob/main/contratos/openapi.yaml) y [G12](https://github.com/FRRe-DS/2026-12-TPI/blob/m6/base-de-datos/openapi.yaml), junto con el [AsyncAPI de G5](https://github.com/FRRe-DS/2026-05-TPI/blob/main/contratos/eventos/m6-viajes.asyncapi.yaml). Dado que estos enlaces apuntan a ramas que continúan evolucionando, es necesario distinguir su contenido actual de las versiones utilizadas en las pruebas.

La revisión posterior a las pruebas muestra diferencias de versión, autenticación y mensajería entre las implementaciones. En particular, el código reciente de G12 incorpora `/api/v1`, autenticación Keycloak y RabbitMQ/outbox. Como sus nombres de exchange y claves de eventos difieren de los de G5, la interoperabilidad requiere un acuerdo adicional. Estas diferencias también impiden dar por equivalentes ambos contratos o atribuir las incorporaciones recientes a la medición histórica.

Para mantener esa distinción, los resultados de Azure se asocian a las imágenes de M6 efectivamente utilizadas: G5 `sha-2df04db` y G12 `sha-37db0f6`. El informe completa esta referencia con la imagen de M8 y los modos de autenticación empleados, de modo que cada medición pueda vincularse con su configuración de origen.

## 4. Entrega técnica y evidencia de verificación

### 4.1. Cambios integrados y pipelines

La siguiente tabla relaciona cada incorporación con el PR que la introdujo y con la evidencia utilizada para verificarla. Así se puede seguir el recorrido desde la propuesta del cambio hasta su ejecución en el repositorio original.

| Trabajo | Cambio en el repositorio original | Verificación conservada |
|---|---|---|
| Telemetría G5 | [PR #3](https://github.com/FRRe-DS/2026-05-TPI/pull/3), integrado | [Validación de métricas y log → traza](../bitacora/2026-11-20-validacion-metricas-g5.md) |
| Telemetría G12 | [PR #28](https://github.com/FRRe-DS/2026-12-TPI/pull/28), integrado | [Validación de ambos grupos con M8](../bitacora/evidencias/2026-11-28-local/README.md) |
| CI y reportes G5 | [PR #6](https://github.com/FRRe-DS/2026-05-TPI/pull/6), commit `2df04db` | [Run 45891429559](https://github.com/FRRe-DS/2026-05-TPI/actions/runs/45891429559) |
| CI G12 | [PR #27](https://github.com/FRRe-DS/2026-12-TPI/pull/27), integrado | [Run 45633634419](https://github.com/FRRe-DS/2026-12-TPI/actions/runs/45633634419) |
| Quality Gate G12 | [PR #33](https://github.com/FRRe-DS/2026-12-TPI/pull/33), commit `5d30760` | [Run 45924883350](https://github.com/FRRe-DS/2026-12-TPI/actions/runs/45924883350) |
| Propuestas de carga | G5: [PR #7](https://github.com/FRRe-DS/2026-05-TPI/pull/7), `33da65d`; G12: [PR #35](https://github.com/FRRe-DS/2026-12-TPI/pull/35), `8713da1` | [Registro de integración y responsabilidades](../bitacora/2026-11-27-implementacion-k6-g05-g12.md) |
| Preparación de imagen y arranque G12 | [PR #34](https://github.com/FRRe-DS/2026-12-TPI/pull/34) y [PR #36](https://github.com/FRRe-DS/2026-12-TPI/pull/36) | Publicación GHCR y espera por TCP a PostgreSQL, documentadas en la nueva bitácora |
| Implementación k6 en repositorios originales | G5: [PR #8](https://github.com/FRRe-DS/2026-05-TPI/pull/8), `7201138`; G12: [PR #40](https://github.com/FRRe-DS/2026-12-TPI/pull/40), `3894b0c` | Integrados el 29/11 según la bitácora; ejecución del workflow manual indicada como siguiente acción |

La configuración de estos controles puede consultarse en los workflows de [G5: m6-viajes.yml](https://github.com/FRRe-DS/2026-05-TPI/blob/2df04db/.github/workflows/m6-viajes.yml) y [G12: ci.yml](https://github.com/FRRe-DS/2026-12-TPI/blob/5d30760/.github/workflows/ci.yml). Para entender cuándo se ejecutan y cómo se evalúan sus resultados, la [estrategia de CI/SAST](ci-sast-estrategia.md) detalla los disparadores, las herramientas y los criterios adoptados.

Las ejecuciones enlazadas dejaron los siguientes resultados:

- **G5, run 45891429559:** 91 unitarios; 67 pruebas de integración en memoria y 16 omitidas; 83 de integración con infraestructura real. Las suites comparten casos: no se suman como pruebas únicas. Reportes: [tests](https://github.com/FRRe-DS/2026-05-TPI/actions/runs/45891429559/artifacts/15151732345) y [SARIF](https://github.com/FRRe-DS/2026-05-TPI/actions/runs/45891429559/artifacts/15151752119).
- **G12, run 45924883350:** 292 unitarios y 232 de integración; Semgrep sin hallazgos en ese análisis. Reportes: [JUnit](https://github.com/FRRe-DS/2026-12-TPI/actions/runs/45924883350/artifacts/15166270685) y [SARIF](https://github.com/FRRe-DS/2026-12-TPI/actions/runs/45924883350/artifacts/15166295697). Cero hallazgos de SAST no prueba ausencia de vulnerabilidades.
- **Flujo significativo automatizado:** crear, arribar, iniciar, completar y consultar historial, junto con controles de autorización. Código: [G5, viajes.e2e-spec.ts](https://github.com/FRRe-DS/2026-05-TPI/blob/2df04db/m6-viajes/test/viajes.e2e-spec.ts), [G5, seguridad.e2e-spec.ts](https://github.com/FRRe-DS/2026-05-TPI/blob/2df04db/m6-viajes/test/seguridad.e2e-spec.ts) y [G12, trips-lifecycle.test.ts](https://github.com/FRRe-DS/2026-12-TPI/blob/5d30760/backend/tests/integration/trips-lifecycle.test.ts). Estas pruebas controladas tienen un alcance diferente del recorrido cloud con M8 real.
- **Controles de fallo:** la bitácora documenta una demostración artificial de test rojo/verde y casos SAST de distinta severidad. Son pruebas del funcionamiento del gate; no se presentan como defectos funcionales reales descubiertos y corregidos.

Estos resultados corresponden a las ejecuciones históricas citadas. En la [revisión del 30/11](../bitacora/evidencias/2026-11-30-revision-entrega/README.md) se verificó el acceso a los 32 enlaces únicos de GitHub citados y se descargaron los cuatro artefactos de pruebas y SAST como respaldo. Los reportes remotos seguían disponibles y las tres ejecuciones enlazadas tenían resultado satisfactorio.

### 4.2. Observabilidad, carga y despliegue

La incorporación de k6 a los repositorios originales deja escenarios, runners locales y workflows manuales de GitHub Actions, con modos `smoke`, `serie`, `limites` e `individual`. Estos workflows se inician mediante `workflow_dispatch` y deben distinguirse de los controles automáticos de CI. Su integración no equivale a una ejecución de carga acreditada: la nueva bitácora indica ejecutar el workflow como siguiente acción. Las mediciones analizadas en este informe siguen siendo las del 28/11, realizadas con los scripts de OpsBoard y M8 real. Los runbooks incorporados a G5/G12 describen QR simulado, por lo que ambas configuraciones deben mantenerse identificadas por separado.

La evidencia de CI se complementa con los archivos necesarios para observar los servicios, generar carga y reconstruir el entorno de pruebas. La siguiente tabla los organiza según los entregables solicitados, para facilitar su consulta durante la revisión y la defensa.

| Entregable exigido | Archivo / evidencia |
|---|---|
| Convención de las tres métricas | [Nombres, unidades, etiquetas y significado](convencion-metricas.md) |
| Dashboard técnico y funcional | [JSON importable de Grafana](../dashboards/m6-observabilidad.json) |
| Configuración OpenTelemetry | [Collector](../observabilidad/otel-collector-config.yaml), [stack de observabilidad](../observabilidad/) |
| Uso de métricas, logs y trazas | [Validación G5](../bitacora/2026-11-20-validacion-metricas-g5.md), [validación G5/G12](../bitacora/evidencias/2026-11-28-local/README.md), [captura Azure](../bitacora/evidencias/2026-11-28-azure/grafana-azure.png) |
| Escenario de carga | [ciclo-de-viaje.js](../k6/escenarios/ciclo-de-viaje.js), [guía k6](../k6/README.md) |
| Ejecución en cloud | [Lanzador Azure](../k6/correr-azure.sh), [consolas y vmstat](../bitacora/evidencias/2026-11-28-azure/) |
| Infraestructura reproducible | [Guía de despliegue](despliegue-azure.md), [recursos y restricciones](entorno-cloud.md), [archivos Azure](../deploy/azure/) |
| Informes de carga | [Informe final de resultados](informe-final.md), [comparativa Azure](../resultados/comparativa.md), [datos complementarios](../resultados/resultados-server/integrado/serie-20261128-205236/) |
| Presentación de apoyo | [M6 DevOps · Presentación 30-11 (v3), en Google Slides](https://docs.google.com/presentation/d/13witv2h-2ghtFIHzCT5JPgJgKCjthp_l2GhVa2MZL1k/edit), accesible durante la revisión |
| Respaldo de reportes CI | [Verificación y cuatro archivos ZIP](../bitacora/evidencias/2026-11-30-revision-entrega/README.md) |

## 5. Hitos y dificultades resueltas

Los entregables anteriores se construyeron a lo largo de los tres hitos previstos por la consigna. La bitácora permite reconstruir el proceso e incluye la preparación e integración de k6 en los repositorios originales. Esa documentación amplía la evidencia de coordinación y permite describir con mayor precisión los aportes de Mariano y Lautaro.

| Hito | Trabajo y evidencia | Resultado documentado |
|---|---|---|
| Diagnóstico y acuerdos | [Relevamiento G5](relevamiento/grupo5.md), [G12](relevamiento/grupo12.md), arquitectura y [propuestas de carga integradas](../bitacora/2026-11-27-implementacion-k6-g05-g12.md) | Escenario y perfil de carga documentados; autorización de ambos grupos para usar M8 real registrada en README |
| Instrumentación y CI | PRs de la sección 4; entradas del [13/11](../bitacora/2026-11-13-observabilidad-local-y-telemetria-g5.md), [16/11](../bitacora/2026-11-16-prueba-100vu-y-pr-telemetria-g5.md), [20/11](../bitacora/2026-11-20-validacion-metricas-g5.md) y [CI](../bitacora/2026-11-25-ci-g12-g05.md) | OpenTelemetry y dashboard común operativos; controles de CI y SAST ejecutados con el criterio registrado para cada grupo |
| Carga y cierre | [Azure 28/11](../bitacora/2026-11-28-despliegue-azure.md), [servidor propio](../bitacora/2026-11-28-serie-k6-entorno-integrado-servidor.md), [informe de resultados](informe-final.md) | Ocho corridas Azure y cuatro complementarias analizadas, con JSON y evidencias conservadas |

Durante la instrumentación se detectó que las diferencias entre las descripciones `HELP` de G5 y G12 impedían exportar familias de métricas con el mismo nombre. La normalización de esas descripciones en el Collector permitió resolver el conflicto; también se realizaron ajustes para correlacionar logs y trazas. Al pasar al entorno cloud, la cuota Azure de 6 vCPU obligó a adaptar la selección de máquinas. Más adelante, tras observar el consumo de memoria durante la serie, se fijó un límite de memoria para Jaeger. El informe de resultados distingue las condiciones medidas de los cambios aplicados después.

## 6. Consulta y reproducción

Los archivos conservados permiten revisar los resultados históricos y preparar una nueva ejecución. Para hacerlo, se propone el siguiente recorrido, teniendo en cuenta que algunos ajustes del despliegue son posteriores a la serie analizada:

1. Leer el informe y abrir los JSON enlazados por fila para comprobar los resultados históricos, sin depender de un dashboard activo.
2. Revisar la [guía Azure](despliegue-azure.md) y el [compose](../deploy/azure/compose.yml), fijando imágenes, autenticación, recursos y ubicación del generador. Las direcciones registradas corresponden al despliegue utilizado para las pruebas.
3. Validar health, el ciclo de viaje y la llegada de telemetría con una prueba breve antes de repetir la serie. El lanzador permite `./k6/correr-azure.sh grupo5 50` y el equivalente para G12 y las demás cargas, desde el entorno configurado.
4. Conservar consola, JSON, identificador de corrida, intervalos de tiempo, recursos y configuración efectiva. Un umbral fallido puede hacer que k6 termine con código distinto de cero aunque haya escrito el resumen; no interpretar eso como ausencia de medición.
5. Declarar si se conservan o reinician los datos. La serie histórica Azure conservó las bases entre corridas. La configuración actual incluye cambios posteriores y no garantiza repetir exactamente aquel estado.

La reproducción también debe considerar las condiciones operativas del entorno histórico: se utilizaron datos de prueba, HTTP sin TLS y modos de autenticación de desarrollo. Las credenciales quedan fuera de esta entrega. En cuanto a los recursos, se había estimado un costo de aproximadamente USD 0,29/h para las VMs, los discos y las IPs; este valor no corresponde a una factura. El retiro del entorno se programó para el 1/12 y queda fuera del período documentado por esta entrega.

## 7. Alcance y trazabilidad de la entrega

Esta entrega reúne las implementaciones, configuraciones y mediciones disponibles al 30/11/2026. La siguiente tabla indica qué evidencia respalda cada parte del trabajo y cómo debe interpretarse.

| Área | Trabajo realizado y evidencia | Alcance de la afirmación |
|---|---|---|
| Integración con Desarrollo | Relevamiento de G5/G12, PRs en los repositorios originales y autorización para probar con M8 real | Los acuerdos documentados cubren el escenario y la ejecución de carga citados; las variantes de contratos se describen en la sección 3 |
| Observabilidad | OpenTelemetry en G5/G12, envío OTLP al Collector, dashboard con tres métricas propias e indicadores técnicos, logs y trazas | El stack autogestionado funciona en el entorno desplegado en Azure. La consigna menciona alternativas propuestas por la cátedra; este repositorio no conserva una lista ni una aceptación académica de la plataforma |
| Calidad automatizada | CI con pruebas, análisis Semgrep, reportes y corridas enlazadas | G12 aplica el criterio de bloqueo registrado; G5 utiliza Semgrep en modo informativo. Los ZIP de respaldo conservan los reportes consultados |
| Rendimiento | Cuatro niveles de carga por grupo en Azure y una serie complementaria de G5 en servidor propio | Las ocho corridas Azure y cuatro complementarias están respaldadas por JSON, bitácora y capturas. Las conclusiones se limitan a esas versiones y condiciones |
| Documentación y defensa | Entrega técnica, informe de resultados, bitácora y [presentación de apoyo](https://docs.google.com/presentation/d/13witv2h-2ghtFIHzCT5JPgJgKCjthp_l2GhVa2MZL1k/edit) | Los documentos separan resultados medidos, observaciones de trazas y recomendaciones. La presentación se mantiene como material colaborativo del equipo |

La visualización de la duración por acción durante la carga procede de la serie complementaria de G5. La captura Azure muestra transiciones y cancelaciones; sus valores se interpretan con los filtros y la ventana temporal indicados en el informe. Para los porcentajes globales de error se emplean los JSON de k6, mientras que la diferencia del panel de Grafana queda explicada como una limitación de su agregación. Así, cada conclusión remite a la fuente que efectivamente la respalda.
