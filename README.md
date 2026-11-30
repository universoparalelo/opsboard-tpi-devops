# TPI DevOps 2026 · Seguimiento de hitos

Plataforma de Solicitud de Viajes Urbanos (Auto/Moto) · DevOps, UTN FRRe.
Consigna completa: [`../TPIntegrador-DevOps-UTN-2026.md`](../TPIntegrador-DevOps-UTN-2026.md)

> Cómo usar este archivo: tildar `[x]` cada tarea al completarla, anotar el responsable y pegar el link de evidencia.
> Una captura suelta no alcanza. Se priorizan links a pipelines, commits, PRs, dashboards y reportes de k6.

## 1. Contexto del equipo

**Módulo asignado:** M6 · Viajes y Ciclo de Vida (estados, arribo, inicio, finalización, cancelación y auditoría).

**Repositorios clonados localmente** (todavía sin desplegar):

| Carpeta local | Origen | Stack | Observaciones |
|---|---|---|---|
| `../2026-05-TPI` | `FRRe-DS/2026-05-TPI` (Grupo 5) | NestJS + TypeScript, PostgreSQL, RabbitMQ, Redis | Ya tiene un workflow de CI (`m6-viajes.yml`), Dockerfile y docker-compose |
| `../2026-12-TPI` | `FRRe-DS/2026-12-TPI` (Grupo 12) | Node `http` nativo + TypeScript, Prisma, PostgreSQL, Vitest | Contrato OpenAPI unificado con el Grupo 5, Dockerfile y docker-compose |

> **Decisión:** trabajamos sobre **ambos repos**. Hay un único dashboard con las mismas métricas para los dos, diferenciadas por el atributo `service.name` / `grupo` (`m6-grupo5` y `m6-grupo12`). Con un selector o variable de dashboard se puede filtrar por grupo o comparar los dos lado a lado. Falta validarlo con el profe y los grupos de Desarrollo, y registrarlo en la bitácora.

**Objetivo de despliegue:** desplegar los servicios en un entorno cloud y consumir las APIs por HTTP desde la web (no localhost). Eso es lo que se mide con k6 y lo que alimenta el dashboard.

### Integrantes y roles

| # | Integrante | Rol | Foco principal |
|---|---|---|---|
| 1 | Todos | Coordinación e integración | Contacto con Desarrollo, actas, issues, bitácora, informe final |
| 2 | Cele | Instrumentación OpenTelemetry | SDK, exporter, APM, trazas y logs |
| 3 | Philippe | Dashboard y métricas del módulo | 3 métricas propias, dashboard técnico y funcional |
| 4 | Franco | CI/CD, Calidad y DevSecOps | Build, unitarios, E2E, SAST (SonarQube Cloud / Semgrep) y Quality Gates |
| 5 | Mariano y Lautaro | Cloud y k6 | Despliegue, scripts de carga, recursos y costos |

### Equipos de Desarrollo contactados

| Grupo | Contacto | Repo | Estado del acuerdo |
|---|---|---|---|
| Grupo 5 | Valentino | `2026-05-TPI` | OK |
| Grupo 12 | Agos | `2026-12-TPI` | OK |

---

## 2. Hito 1 · Diagnóstico y acuerdos

**Fecha límite:** _(completar)_ · **Evidencia:** acta breve, arquitectura, issues y acuerdos Dev–DevOps.

### Integración y relevamiento
- [x] Definido: se trabaja sobre ambos repos (Grupo 5 y Grupo 12). Falta confirmar el alcance con el profe · Resp.: _ _ _
- [ ] Acordar la convención común de nombres de métricas y atributos (`service.name`, `grupo`) para que ambos repos sean comparables en un solo dashboard · Resp.: _ _ _
- [ ] Contactar a los grupos de Desarrollo y acordar canal de comunicación · Resp.: _ _ _
- [ ] Obtener permisos de escritura / fork en los repositorios originales · Resp.: _ _ _
- [x] Relevar funcionalidades, endpoints y dependencias del módulo (M5, M7, M8, etc.) · [Relevamiento de G5 y G12](docs/relevamiento/README.md) · Resp.: Cele
- [x] Diagrama de arquitectura del módulo y sus integraciones · [Mapa de integraciones](docs/relevamiento/README.md#3-mapa-de-integraciones-de-m6) y [diagrama de telemetría](docs/arquitectura.md) · Resp.: Cele
- [ ] Acta del primer acuerdo Dev–DevOps (alcance, responsabilidades, forma de trabajo con PRs) · Resp.: _ _ _
- [ ] Armar el backlog como issues en el repo o en un tablero · Resp.: _ _ _

### Propuestas técnicas
- [ ] Elegir la plataforma APM / observabilidad (con plan gratuito) y justificar · Resp.: _ _ _
- [x] Definir las **3 métricas propias de M6** y qué mide cada una · [Sección 6](#6-métricas-propias-de-m6) y [convención](docs/convencion-metricas.md) · Resp.: Cele
- [x] Elegir la herramienta SAST (SonarQube Cloud, Semgrep o CodeQL) · Resp.: Franco ([`docs/ci-sast-estrategia.md`](docs/ci-sast-estrategia.md))
- [x] Proponer el flujo E2E a automatizar · Resp.: Franco ([`docs/ci-sast-estrategia.md`](docs/ci-sast-estrategia.md))
- [x] Proponer el flujo de k6 (endpoints, datos de prueba, duración, rampa de usuarios) · [Escenario](k6/escenarios/ciclo-de-viaje.js) y [decisiones de diseño](bitacora/2026-11-13-observabilidad-local-y-telemetria-g5.md#decisiones-de-diseño-a-acordar-con-desarrollo); propuesta interna, falta acordarla con Desarrollo · Resp.: Cele
- [x] Elegir el entorno cloud y estimar costos / cuotas · Azure for Students, East US 2 · [diseño y costos](docs/despliegue-azure.md) · Resp.: Mariano y Lautaro

### Cierre del hito
- [x] Primera entrada de bitácora cargada (formato en sección 7) · Resp.: Franco (entradas del 2026-11-16); Philippe registró la [validación local de métricas del Grupo 5](bitacora/2026-11-20-validacion-metricas-g5.md)
- [ ] Registrar impedimentos o dependencias externas detectados · Resp.: _ _ _

---

## 3. Hito 2 · Instrumentación y CI

**Fecha límite:** _(completar)_ · **Evidencia:** PRs aceptados, dashboard, trazas y ejecuciones de CI.

### Despliegue (prerrequisito para el Hito 3)
- [x] Desplegar M6 en cloud (app + PostgreSQL y lo que requiera) · Azure VM `vm-app` con Docker Compose · [bitácora](bitacora/2026-11-28-despliegue-azure.md) · Resp.: Mariano y Lautaro
- [x] Exponer la API por URL pública y verificarla con una consulta real · G5 `http://172.177.115.88:3000`, G12 `http://172.177.115.88:3006`; health 200 y viajes con QR real · Resp.: Mariano y Lautaro
- [x] Cargar datos de prueba en el entorno · la serie k6 generó decenas de miles de viajes por grupo · Resp.: Mariano y Lautaro
- [x] Documentar el entorno: recursos, región, límites del plan · [entorno-cloud.md](docs/entorno-cloud.md) · Resp.: Mariano y Lautaro

### OpenTelemetry y dashboard
- [x] Instrumentar el servicio con OpenTelemetry (trazas, métricas, logs) · **Grupo 5:** [PR #3](https://github.com/FRRe-DS/2026-05-TPI/pull/3) · **Grupo 12:** [PR #28](https://github.com/FRRe-DS/2026-12-TPI/pull/28), mergeado · Ambos validados localmente el 2026-11-28 · Resp.: Cele
- [x] Configurar la exportación OTLP de G5 y G12 al Collector y el stack de observabilidad desplegado en Azure (Prometheus, Jaeger, Loki y Grafana) · [configuración](observabilidad/) y [despliegue](docs/despliegue-azure.md) · Resp.: Cele
- [x] Implementar las 3 métricas propias de M6 · **Grupo 5:** [PR #3](https://github.com/FRRe-DS/2026-05-TPI/pull/3) · **Grupo 12:** [PR #28](https://github.com/FRRe-DS/2026-12-TPI/pull/28) · Ambas visibles en el dashboard local · Resp.: Cele
- [x] Dashboard con indicadores técnicos para ambos grupos: requests, latencia, errores, CPU y memoria · [Validación local G5 y G12 del 2026-11-28](bitacora/evidencias/2026-11-28-local/README.md) · Resp.: Philippe
- [x] Dashboard con las 3 métricas propias para ambos grupos · [Validación local G5 y G12 del 2026-11-28](bitacora/evidencias/2026-11-28-local/README.md) · Resp.: Philippe
- [x] Demostrar el uso de una traza y su log para investigar una operación · [Consulta de viaje del Grupo 5 validada localmente](bitacora/2026-11-20-validacion-metricas-g5.md) · Resp.: Philippe

### Integración continua

Responsable: Franco. [Bitácora con las corridas, reportes y acuerdos de G05 y G12](bitacora/2026-11-25-ci-g12-g05.md).

| Verificación | G12 | G05 |
|---|---|---|
| Tipos, unitarios, integración y E2E | Integrado en [PR #27](https://github.com/FRRe-DS/2026-12-TPI/pull/27), con PostgreSQL, M8 simulado y reportes JUnit. | Reportes Jest integrados en [PR #6](https://github.com/FRRe-DS/2026-05-TPI/pull/6). Pasaron tipos, contratos y las pruebas con PostgreSQL, RabbitMQ y Redis en la [primera corrida en main](https://github.com/FRRe-DS/2026-05-TPI/actions/runs/45891429559). |
| SAST | Semgrep con SARIF disponible en la [corrida de la rama base](https://github.com/FRRe-DS/2026-12-TPI/actions/runs/45633634419). | Semgrep informativo integrado. [SARIF de main](https://github.com/FRRe-DS/2026-05-TPI/actions/runs/45891429559/artifacts/15151752119). |
| Disparadores | PR y push sobre `m6/base-de-datos` en cambios de M6. | PR y push en cambios de M6. Publicación en GHCR en pushes a `main`. |
| Quality Gates | El [PR #33](https://github.com/FRRe-DS/2026-12-TPI/pull/33) integró el check de Semgrep. Los hallazgos altos o críticos dejan el check en rojo y los warnings quedan en el reporte. Queda configurar los checks obligatorios en la rama base. | G05 aprobó integrar con Semgrep informativo. Queda acordar el umbral de bloqueo. [Visto bueno](https://github.com/FRRe-DS/2026-05-TPI/pull/6#issuecomment-7201406120). |

- [x] Evidencia de un fallo detectado y su corrección en una rama de demostración de G12. [Corrida roja](https://github.com/FRRe-DS/2026-12-TPI/actions/runs/45633766132) y [corrida verde](https://github.com/FRRe-DS/2026-12-TPI/actions/runs/45633963994).

### Cierre del hito
- [x] Bitácora actualizada con enlaces a corridas, reportes, PR y evidencia de observabilidad · [CI](bitacora/2026-11-25-ci-g12-g05.md) y [métricas G5](bitacora/2026-11-20-validacion-metricas-g5.md) · Resp.: Equipo DevOps

---

## 4. Hito 3 · Carga y cierre

**Fecha límite:** _(completar)_ · **Evidencia:** scripts, reportes por carga, gráficas, bitácora completa y síntesis.

### Preparación
- [ ] Acordar con Desarrollo los escenarios, duración y rampa de usuarios · Resp.: _ _ _
- [x] Script k6 con operaciones reales de M6 · [Escenario](k6/escenarios/ciclo-de-viaje.js) y [prueba breve local con Grupo 5](bitacora/2026-11-20-validacion-metricas-g5.md) · Resp.: Philippe
- [x] Definir dónde corre el generador de carga y verificar que no limite los resultados · `vm-k6` aislado en la misma VNet; CPU máxima 43 % · [comparativa](resultados/comparativa.md) · Resp.: Mariano y Lautaro
- [x] Confirmar autorización de uso, datos de prueba, cuotas y costos · G5 y G12 dieron el OK; cuotas y costos en [entorno-cloud.md](docs/entorno-cloud.md) · Resp.: Mariano y Lautaro

### Ejecución (registrar las 4 corridas con la misma metodología)

| Escenario | VUs | Ejecutado | Reporte / Link | Latencia p50/p95/p99 | Throughput (req/s) | % errores | CPU / Mem |
|---|---|---|---|---|---|---|---|
| A · Base | 50 | G5 y G12 · 28/11 | [comparativa](resultados/comparativa.md) | G5 31 ms / 1,18 s / 1,52 s<br>G12 38 ms / 0,98 s / 1,29 s | 91,8 / 97,9 | 0,00 / 0,00 | app 40-62 % · 2,7-9,3 GB · k6 ≤ 7 % |
| B · Intermedio | 100 | G5 y G12 · 28/11 | [comparativa](resultados/comparativa.md) | G5 129 ms / 2,77 s / 3,12 s<br>G12 135 ms / 2,61 s / 3,20 s | 111,5 / 112,1 | 1,52 / 0,65 | app 54-63 % · 4,3-10,4 GB · k6 ≤ 7 % |
| C · Alto | 500 | G5 y G12 · 28/11 | [comparativa](resultados/comparativa.md) | G5 70 ms / 3,14 s / 55,92 s<br>G12 57 ms / 6,21 s / 56,42 s | 121,7 / 124,0 | 21,68 / 4,96 | app 64-69 % · 5,9-11,7 GB · k6 7-43 % |
| D · Extremo | 1000 | G5 y G12 · 28/11 | [comparativa](resultados/comparativa.md) | G5 59 ms / 3,22 s / 57,97 s<br>G12 86 ms / 26,69 s / 52,82 s | 157,7 / 160,5 | 23,08 / 10,93 | app 65-69 % · 7,6-12,7 GB · k6 9-23 % |

### Análisis y cierre
- [x] Correlacionar las corridas con el dashboard y los recursos cloud · [captura del dashboard](bitacora/evidencias/2026-11-28-azure/grafana-azure.png) y [comparativa](resultados/comparativa.md) · Resp.: Mariano y Lautaro
- [x] Tabla comparativa 50 / 100 / 500 / 1000 VUs · [comparativa.md](resultados/comparativa.md) · Resp.: Mariano y Lautaro
- [x] Identificar límites y cuellos de botella · event loop de Node y timeout del M8, en [comparativa.md](resultados/comparativa.md) · Resp.: Mariano y Lautaro
- [x] Recomendaciones de mejora fundamentadas · [comparativa.md](resultados/comparativa.md) · Resp.: Mariano y Lautaro
- [x] Evidencias de las 3 métricas del módulo durante la carga · [captura del dashboard en Azure](bitacora/evidencias/2026-11-28-azure/grafana-azure.png) y [comparativa](resultados/comparativa.md) · Resp.: Mariano y Lautaro
- [x] Informe final y síntesis ejecutiva de M6 · [informe de resultados](docs/informe-final.md) y [síntesis en la entrega](docs/entrega-final.md#1-síntesis-ejecutiva-de-m6) · Resp.: equipo DevOps
- [x] Entrega técnica: enlaces a repos, PRs, CI, tests, scripts k6, dashboards, config de OTel y entorno cloud · [entrega final](docs/entrega-final.md) · Resp.: equipo DevOps

---

## 5. Entrega final y coloquio

Plan de despliegue y checklist de Azure: [`docs/despliegue-azure.md`](docs/despliegue-azure.md).

- [x] Entrega técnica completa · [documento y evidencias](docs/entrega-final.md)
- [x] Informe de resultados · [mediciones, análisis y recomendaciones](docs/informe-final.md)
- [ ] Presentación preparada, coordinada con el grupo de Desarrollo
- [ ] Cada integrante puede explicar su contribución, las decisiones, las pruebas, las métricas y los resultados

## 6. Métricas propias de M6

Ya implementadas en el servicio del Grupo 5 mediante el [PR de telemetría #3](https://github.com/FRRe-DS/2026-05-TPI/pull/3) y en el Grupo 12 mediante el [PR #28](https://github.com/FRRe-DS/2026-12-TPI/pull/28). La [validación local del 2026-11-28](bitacora/evidencias/2026-11-28-local/README.md) comprobó datos reales de los dos servicios en el mismo dashboard, incluido un viaje G5 → M8 real.
Los nombres, etiquetas y unidades están en [docs/convencion-metricas.md](docs/convencion-metricas.md).

| Métrica | Qué mide | Por qué sirve |
|---|---|---|
| `m6_trip_transitions` | Cuenta transiciones de estado ya guardadas; el dashboard muestra transiciones por minuto y por estado destino | Permite observar el flujo de viajes |
| `m6_trip_cancellations` | Cuenta cancelaciones por rol y motivo; el dashboard deriva una tasa sobre los viajes creados | Permite observar dónde se interrumpe el flujo |
| `m6_transition_duration` | Mide en segundos la ejecución de cada operación, incluida la validación del QR durante `start` | Permite detectar operaciones lentas |

## 7. Bitácora

Formato mínimo de cada entrada (una por tarea relevante, en orden cronológico):

```
### AAAA-MM-DD · [responsable/s] · M6
- Objetivo:
- Tarea ejecutada:
- Decisiones / acuerdos con Desarrollo:
- Repositorio / issue / PR:
- Evidencia (URL, captura o reporte):
- Resultado:
- Dificultad o bloqueo:
- Siguiente acción:
```

### Entradas

<!-- Agregar las entradas nuevas debajo, de la más antigua a la más reciente -->

### 2026-11-13 · Cele · M6
- Objetivo: tener un entorno local donde M6 envíe trazas, métricas y logs, verlos en un dashboard y generar carga con k6.
- Tarea ejecutada: stack local de observabilidad (OpenTelemetry Collector, Jaeger, Prometheus, Loki y Grafana), instrumentación OpenTelemetry del servicio del Grupo 5, dashboard de Grafana, escenario y lanzador de k6, corrida de humo con 50 VUs y relevamiento de los repos del Grupo 5 y del Grupo 12.
- Decisiones / acuerdos con Desarrollo: ninguno cerrado. Quedan a acordar la convención de métricas, el diseño del escenario de carga (un usuario nuevo por iteración y varios tokens `SYSTEM`, por los límites de pedidos de los servicios) y el despliegue.
- Repositorio / issue / PR: `opsboard-tpi-devops` · commits `4f387c5`, `cd68f9b` y `b6abebc`.
- Evidencia (URL, captura o reporte): [entrada detallada](bitacora/2026-11-13-observabilidad-local-y-telemetria-g5.md), [stack](observabilidad/), [dashboard](dashboards/m6-observabilidad.json), [escenario k6](k6/escenarios/ciclo-de-viaje.js) y [relevamiento](docs/relevamiento/README.md).
- Resultado: trazas, métricas y logs del Grupo 5 llegan y se correlacionan en el entorno local. La corrida de 50 VUs completó 5306 solicitudes sin fallas (p95 396 ms), tomadas de la consola de k6; el resumen JSON no se guardó por un error de permisos ya corregido.
- Dificultad o bloqueo: logs que no llegaban a Loki (registro global de `api-logs` distinto del de `api`), trazas sueltas del relevador de eventos, y el selector "All" de Grafana rechazado por Loki. Todos resueltos. Las pruebas son de funcionamiento, no mediciones válidas: k6 y el servicio compartían la misma máquina.
- Siguiente acción: abrir el PR de telemetría al Grupo 5 y validar con 100 VUs.

### 2026-11-16 · Franco · M6 (Parte 1)
- Objetivo: Definir la estrategia de CI/CD, Quality Gates y herramienta SAST para G5 y G12, y preparar los pipelines de integración continua.
- Tarea ejecutada: Relevamiento de `.github/workflows/m6-viajes.yml` (G5) y `backend/package.json` + `vitest.integration.config.ts` (G12); redacción de [`docs/ci-sast-estrategia.md`](docs/ci-sast-estrategia.md).
- Decisiones / acuerdos con Desarrollo: Se documentan los Quality Gates y el flujo E2E estándar de M6.
- Repositorio / issue / PR: `opsboard-tpi-devops` · commit `a9cda96`.
- Evidencia (URL, captura o reporte): [`docs/ci-sast-estrategia.md`](docs/ci-sast-estrategia.md).
- Resultado: Base documental inicial subida a `main`.
- Dificultad o bloqueo: Grupo 12 no tiene carpeta `.github/` ni rama `main` (trabaja sobre `m6/base-de-datos`).
- Siguiente acción: Validar permisos de herramientas SAST y ejecutar pruebas locales con Docker en Grupo 12.

### 2026-11-16 · Franco · M6 (Parte 2)
- Objetivo: Confirmar el stack SAST/SCA definitivo sin costo ni bloqueos de organización y validar localmente el pipeline completo de Grupo 12 con Docker.
- Tarea ejecutada:
  - Verificación de permisos en GitHub (*Advanced Security*: CodeQL y carga SARIF habilitados con rol Repo Admin; descarte fundado de SonarQube Cloud por requerir Owner de `FRRe-DS`, límite de 5 usuarios y licencia OSI, y de GitHub Code Quality por consumo de action minutes).
  - Ejecución local completa en `2026-12-TPI`: `prisma generate`, `tsc --noEmit` (`0` errores), `npm audit --omit=dev` (`0` high), Vitest unitarios (`221/221` OK), Vitest `test:integration` contra PostgreSQL 16 en Docker (`228/228` OK) y `semgrep scan` (`18` archivos, `0` hallazgos).
  - Diseño local de `.github/workflows/ci.yml` (con exportación de reportes JUnit y SARIF) y `.github/workflows/codeql.yml` para Grupo 12.
- Decisiones / acuerdos con Desarrollo: se propuso **GitHub CodeQL + Semgrep (`1.184.0`) + `npm audit` + reportes de tests/cobertura**; el acuerdo sobre Quality Gates seguía pendiente. Se detectaron 3 PRs abiertos en G12 (#7, #24, #25) y el PR #3 (`telemetria`) en G5; se coordina envío de PRs previa reunión/mensaje con Agos (G12) y Valentino (G5).
- Repositorio / issue / PR: `opsboard-tpi-devops` (actualización de estrategia y bitácora) · `2026-12-TPI` (workflows locales listos para PR).
- Evidencia (URL, captura o reporte): [`docs/ci-sast-estrategia.md`](docs/ci-sast-estrategia.md).
- Resultado: Pipeline de Grupo 12 validado de punta a punta en local; confirmado que Semgrep CE no detecta JWT sin verificación de firma (`auth.middleware.ts`) ni panel `/api/*` abierto, por lo que se registra como deuda de seguridad a tratar con G12.
- Dificultad o bloqueo: Grupo 12 no incluye `@vitest/coverage-v8` en `package.json`; se propondrá a Desarrollo sumarlo para reportar cobertura.
- Siguiente acción: Revisar/pushear actualización de `opsboard-tpi-devops`, enviar propuesta de PR a Agostina (G12) y continuar con la validación local de Grupo 5 (`test:infra`, `test:cov`, Semgrep y rama `telemetria`).

### 2026-11-16 · Cele · M6
- Objetivo: validar el entorno con una corrida de 100 VUs y entregar la instrumentación del Grupo 5 al repositorio original.
- Tarea ejecutada: corrida local de 100 VUs; controles previos al PR reproduciendo el CI del Grupo 5 (tipos, 74 unitarios, 79 de integración con infraestructura real, `npm audit` y construcción de la imagen Docker); rama `telemetria` en cuatro commits y pull request desde un fork.
- Decisiones / acuerdos con Desarrollo: el Grupo 5 aceptó el PR; falta acordar con ambos grupos la convención de nombres de métricas y atributos.
- Repositorio / issue / PR: [FRRe-DS/2026-05-TPI#3](https://github.com/FRRe-DS/2026-05-TPI/pull/3), mergeado el 2026-11-18.
- Evidencia (URL, captura o reporte): [entrada detallada](bitacora/2026-11-16-prueba-100vu-y-pr-telemetria-g5.md) y [resumen de k6 con 100 VUs](resultados/grupo5/100vu/resumen-grupo5-100vu-20261116-200911.json).
- Resultado: instrumentación del Grupo 5 integrada. En la corrida de 100 VUs: 7691 solicitudes (94,5 req/s), 0 % de fallas, latencia p50 484 ms, p95 1187 ms y p99 1528 ms; con 50 VUs el p95 había sido 396 ms.
- Dificultad o bloqueo: k6 y el servicio comparten recursos en la misma máquina, así que las cifras no son mediciones válidas del servicio. El Grupo 12 no está instrumentado en el repo original (PR #28 abierto).
- Siguiente acción: revisar el PR de telemetría del Grupo 12, acordar la convención de métricas y definir con el equipo de cloud dónde correr k6.

### 2026-11-20 · Philippe · M6
- Objetivo: validar localmente las tres métricas propias del Grupo 5 en Grafana con operaciones reales de viajes.
- Tarea ejecutada: creación, finalización y cancelación de viajes de prueba; revisión del dashboard y de los contadores en Prometheus.
- Evidencia y resultado: [entrada detallada de bitácora con capturas](bitacora/2026-11-20-validacion-metricas-g5.md). Se observaron 9 creaciones, 5 finalizaciones y 4 cancelaciones acumuladas; las tres métricas propias, indicadores técnicos HTTP/CPU/memoria y el vínculo log → traza de una consulta de viaje aparecieron en Grafana local.
- Dificultad y siguiente acción: un arribo inicial recibió 403 por usar el rol SYSTEM; falta verificar PostgreSQL p95, k6 y el Grupo 12.

### 2026-11-25 · Franco · M6

- [CI y coordinación con G12 y G05](bitacora/2026-11-25-ci-g12-g05.md). G12 tiene CI integrado y verificado en su rama base. G05 está en revisión con los reportes del PR.

### 2026-11-26 · Franco · M6

- [Criterio SAST de G12 y evidencia del Quality Gate](bitacora/2026-11-25-ci-g12-g05.md#seguimiento-del-2611--quality-gate-de-g12). G12 confirmó el criterio de severidad. El check se integró en la rama base y queda pendiente configurarlo como obligatorio.
- [Integración del CI de G05](bitacora/2026-11-25-ci-g12-g05.md#seguimiento-del-2611--integración-de-g05). G05 aprobó el PR #6 con Semgrep informativo. La primera corrida en `main` publicó los reportes y la imagen en GHCR.

### 2026-11-27 · Mariano y Lautaro · M6
- Objetivo: integrar la propuesta de pruebas de carga (`k6/PROPUESTA.md`), preparar la imagen de G12 para despliegue e implementar el escenario k6, runner local y workflow manual de GitHub Actions en los repositorios originales de Grupo 5 y Grupo 12.
- Tarea ejecutada: redacción de `k6/PROPUESTA.md` (PR #7 en G05 y PR #35 en G12) y soporte de imagen/arranque en G12 (PR #34 y PR #36) por Mariano; implementación en `devops/k6-implementacion` de `k6/escenarios/ciclo-de-viaje.js`, `k6/correr-local.sh` (Docker `grafana/k6:0.54.0`), `k6/README.md`, `.github/workflows/k6.yml` (`workflow_dispatch` con modos `smoke`, `serie`, `limites` e `individual`) y `.gitignore` por Lautaro, adaptados a cada stack (JWT HS256 + `/trips` en G05; demo auth + `/api/v1/trips` en G12).
- Decisiones / acuerdos con Desarrollo: se mantiene la especificación cerrada en `k6/PROPUESTA.md`, sin cambios al código de aplicación ni al contrato.
- Repositorio / issue / PR:
  - G05 (`FRRe-DS/2026-05-TPI`): [PR #7](https://github.com/FRRe-DS/2026-05-TPI/pull/7) (`33da65d`) y [PR #8](https://github.com/FRRe-DS/2026-05-TPI/pull/8) (`7201138`), ambos mergeados.
  - G12 (`FRRe-DS/2026-12-TPI`): [PR #34](https://github.com/FRRe-DS/2026-12-TPI/pull/34), [PR #35](https://github.com/FRRe-DS/2026-12-TPI/pull/35) (`8713da1`), [PR #36](https://github.com/FRRe-DS/2026-12-TPI/pull/36) y [PR #40](https://github.com/FRRe-DS/2026-12-TPI/pull/40) (`3894b0c`), todos mergeados.
- Evidencia (URL, captura o reporte): [entrada detallada](bitacora/2026-11-27-implementacion-k6-g05-g12.md), commit [`c58a4ab`](https://github.com/FRRe-DS/2026-05-TPI/commit/c58a4ab) / [`7201138`](https://github.com/FRRe-DS/2026-05-TPI/commit/7201138) (G05) y commit [`3e1a107`](https://github.com/FRRe-DS/2026-12-TPI/commit/3e1a107) / [`3894b0c`](https://github.com/FRRe-DS/2026-12-TPI/commit/3894b0c) (G12).
- Resultado: propuestas e implementación completa de k6 integradas en las ramas principales de ambos repositorios (PR #8 y PR #40 aprobados por Mariano y mergeados el 29/11).
- Dificultad o bloqueo: ninguno; las ramas de implementación quedaron sin conflictos frente a `main` y `m6/base-de-datos`.
- Siguiente acción: ejecutar el workflow manual en GitHub Actions cuando corresponda configurando `K6_BASE_URL` (y `K6_JWT_SECRETO` en G05).

### 2026-11-28 · Equipo DevOps · M6

- Objetivo: validar localmente G5 y G12 con las imágenes publicadas, M8 real del G10 y el dashboard común.
- Tarea ejecutada: se levantaron G5, G12, PostgreSQL, RabbitMQ, Redis, M8 G10, Collector, Prometheus, Loki, Jaeger y Grafana; se generaron viajes completos y cancelaciones en ambos; se ejecutó un smoke de k6 con 2 VUs; se probó G5 y G12 contra el M8 real.
- Resultado: las tres métricas propias, HTTP/CPU/memoria/PostgreSQL, logs y trazas de los dos servicios aparecen en el dashboard. Smoke k6: G5 225 checks y G12 225 checks, 0 fallas; p95 86,71 ms y 77,57 ms. G5 → M8 y G12 → M8 completaron viajes con QR real.
- Dificultad y corrección: el exporter Prometheus rechazaba familias completas porque G5 y G12 exportaban el mismo nombre con distinto `HELP`. Se normalizaron las descripciones en el Collector y desaparecieron los errores.
- Evidencia: [validación local 2026-11-28](bitacora/evidencias/2026-11-28-local/README.md).
- Siguiente acción: corregir `AUTH_MODE` de k6 para G12 y desplegar el stack en Azure.

### 2026-11-28 · Mariano y Lautaro · M6
- Objetivo: desplegar el stack validado (G5, G12, M8 real y observabilidad) en Azure for Students y ejecutar la serie formal de k6 (50, 100, 500 y 1000 VUs) con el generador separado.
- Tarea ejecutada: aprovisionamiento e infraestructura en Azure (`vm-app` B4ms, `vm-k6` D2s_v3, VNet, Docker Compose y proxy nginx para Swagger de G5) por Mariano; ejecución y análisis conjunto de la serie k6 en cloud (50, 100, 500 y 1000 VUs para G5 y G12) y correlación con Grafana y recursos de las VMs.
- Decisiones / acuerdos con Desarrollo: autorización confirmada de G5 y G12 para ejecutar la serie de carga contra las APIs con M8 real.
- Repositorio / issue / PR: `opsboard-tpi-devops` · commits `157cb50`, `e692983`, `a9f0423`, `d6e61af`, `a3272be` y `88261a7`.
- Evidencia (URL, captura o reporte): [entrada detallada](bitacora/2026-11-28-despliegue-azure.md), [comparativa 50/100/500/1000 VUs](resultados/comparativa.md), [captura del dashboard](bitacora/evidencias/2026-11-28-azure/grafana-azure.png), [entorno cloud](docs/entorno-cloud.md) y [`deploy/azure/`](deploy/azure/).
- Resultado: serie completa ejecutada con `vm-k6` sin saturar (CPU máx. 43 %); se identificó saturación del event loop de Node (~120-160 req/s), timeout compartido con M8 (3 s) y retención de 10,6 GB en memoria por Jaeger all-in-one (limitado luego a 2 GB).
- Dificultad o bloqueo: cuota regional de 6 vCPU en East US 2, error de SKU ARM en `vm-k6` resuelto cambiando a `D2s_v3`, bloqueo de salida al puerto 22 resuelto moviendo `sshd` a 443 y rotación de IP pública del ISP.
- Siguiente acción: dejar el entorno disponible para la defensa del lunes y dar de baja `rg-m6-tpi` el martes 1/12.

## 8. Riesgos y dependencias a registrar temprano

- Hay dos repos de M6 (Grupo 5 y Grupo 12) con stacks distintos (NestJS vs. Node nativo). La instrumentación y el CI se duplican, y las métricas deben quedar con los mismos nombres para ser comparables.
- Las corridas de k6 se multiplican: 4 escenarios x 2 repos. Contar el consumo de cuota (virtual user hours) antes de empezar.
- M6 depende de otros módulos (M5, M7, M8) que pueden no estar desplegados. Acordar mocks o stubs y registrarlo.
- Los repos todavía están sin desplegar: la [prueba breve de k6 del Grupo 5](bitacora/2026-11-20-validacion-metricas-g5.md) sólo valida el flujo local. La comparativa en cloud necesita entornos desplegados y acordados.
- El plan gratuito del APM y del cloud puede limitar las pruebas de 500 y 1000 VUs. Revisar cuotas antes de ejecutar.
- Correr k6 desde una máquina local puede limitar los resultados (red, CPU). Documentarlo y verificarlo.
