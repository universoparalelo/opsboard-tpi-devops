# Propuesta, soporte CI e implementación de pruebas de carga con k6 en G05 y G12

**Fecha:** 27/11/2026 (PRs de implementación mergeados el 29/11/2026)

**Responsable:** Mariano y Lautaro · Cloud y k6

## Objetivo

Acordar la especificación de carga (`k6/PROPUESTA.md`), dejar lista la publicación de imagen de G12 para despliegue y entregar implementados los escenarios de k6 (`grafana/k6:0.54.0`), el runner local y el workflow manual de GitHub Actions en los repositorios originales de Grupo 5 y Grupo 12.

## Propuestas y soporte previo en CI (Mariano)

Antes de implementar el código de k6 se integraron los PRs de propuesta y preparación de imagen:

- **Grupo 5 (`FRRe-DS/2026-05-TPI`):** [PR #7](https://github.com/FRRe-DS/2026-05-TPI/pull/7) (`devops/k6-propuesta` → `main`, `docs(k6): propuesta de pruebas de carga para M6`), redactado por `marianoInsa` y mergeado el 27/11/2026 (`33da65d`) por `n1krov`.
- **Grupo 12 (`FRRe-DS/2026-12-TPI`):**
  - [PR #35](https://github.com/FRRe-DS/2026-12-TPI/pull/35) (`devops/k6-propuesta` → `m6/base-de-datos`, `docs(k6): propuesta de pruebas de carga para M6`), redactado por `marianoInsa` y mergeado el 27/11/2026 (`8713da1`) por `n1krov`.
  - [PR #34](https://github.com/FRRe-DS/2026-12-TPI/pull/34) (`m6/ghcr-imagen` → `m6/base-de-datos`, publicación de imagen GHCR de `m6-viajes-g12`) y [PR #36](https://github.com/FRRe-DS/2026-12-TPI/pull/36) (`devops/fix-pg-wait` → `m6/base-de-datos`, espera por TCP a PostgreSQL antes de arrancar).

## Implementación de k6 realizada (Lautaro)

Se trabajó sobre las ramas `devops/k6-implementacion` en ambos repositorios (`c58a4ab` en G05 y `3e1a107` en G12) con el commit `feat(k6): implementar escenario, runner local y workflow de pruebas de carga`.

### Archivos agregados en cada repositorio

| Archivo | Qué resuelve | G05 (`c58a4ab`) | G12 (`3e1a107`) |
|---|---|---|---|
| `k6/escenarios/ciclo-de-viaje.js` | Ciclo de viaje completo (`POST` crear → arribo → 15 % cancela / 85 % inicia + completa → 20 % lecturas `GET`), modos `smoke`, `serie` (50/100/500/1000 VUs), `limites` (500 VUs forzando `429`) e `individual` | Autenticación JWT HS256 (`JWT_SECRETO`, `JWT_EMISOR`, `JWT_AUDIENCIA`) y rutas `/trips*` | Autenticación demo (`ENABLE_DEMO_AUTH=true`) y rutas `/api/v1/trips*` |
| `k6/correr-local.sh` | Runner Docker (`grafana/k6:0.54.0`) con chequeo previo de `/health` y guardado de resumen JSON y log | Puerto default `3000`; requiere `JWT_SECRETO` | Puerto default `3006`; sin secreto local |
| `k6/README.md` | Runbook de ejecución local y parámetros por modo | Documenta `VALIDADOR_QR=simulado` y `REGISTRO_TARIFA=ninguno` | Documenta `ENABLE_DEMO_AUTH=true` y `M8_API_URL=""` |
| `.github/workflows/k6.yml` | Workflow manual (`workflow_dispatch`) con selector de modo, VUs, rampa, duración, lecturas, concurrencia única y subida de artifacts | `M6 Viajes - Pruebas de carga (k6)` | `M6 Viajes (G12) - Pruebas de carga (k6)` |
| `.gitignore` | Excluye resultados locales generados por las corridas | `k6/resultados/` | `k6/resultados/` |

## Estado e integración

Los dos Pull Requests de implementación fueron abiertos por Lautaro (`n1krov`), aprobados por Mariano (`marianoInsa`) y mergeados el 29/11/2026:

- **Grupo 5:** [PR #8](https://github.com/FRRe-DS/2026-05-TPI/pull/8) mergeado en `main` (`7201138`).
- **Grupo 12:** [PR #40](https://github.com/FRRe-DS/2026-12-TPI/pull/40) mergeado en `m6/base-de-datos` (`3894b0c`).
