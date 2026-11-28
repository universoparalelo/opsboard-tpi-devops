# Despliegue en Azure

**Objetivo:** llevar a Azure el mismo stack validado localmente, sin cambiar la topología: G5, G12, M8 real, PostgreSQL, RabbitMQ, Redis, OpenTelemetry, Prometheus, Loki, Jaeger y Grafana.

**Estado de partida:** stack local validado el 2026-11-28. Evidencia en `bitacora/evidencias/2026-11-28-local/`. Commit de OpsBoard: `main` al momento del despliegue.

## Arquitectura

Una VM Ubuntu 24.04 con Docker Compose:

| Componente | Imagen / recurso | Exposición |
|---|---|---|
| G5 | `ghcr.io/frre-ds/m6-viajes:sha-2df04db` | Pública, detrás de Caddy |
| G12 | `ghcr.io/frre-ds/m6-viajes-g12:sha-37db0f6` | Pública, detrás de Caddy |
| M8 G10 | `ghcr.io/frre-ds/2026-10-tpi-backend:sha-4f0aff12...` | Solo generación de QR si k6 la necesita |
| PostgreSQL | 3 instancias locales | Nunca pública |
| RabbitMQ / Redis | 2 instancias locales | Nunca públicas |
| Observabilidad | Collector, Prometheus, Loki, Jaeger, Grafana | Grafana con autenticación |
| Proxy/TLS | Caddy | 80/443 |

## VM

- **B2ms** (2 vCPU, 8 GB) mínimo.
- **B4ms** (4 vCPU, 16 GB) recomendado para las corridas de 500/1000 VUs.
- Ubuntu 24.04, 40 GB de disco.
- IP pública estática.
- Región: East US 2 como primera opción.
- NSG:
  - 22 solo desde la IP administrativa.
  - 80 y 443 desde cualquier lugar.
  - Ningún puerto de PostgreSQL, RabbitMQ o Redis abierto.

## Pasos

1. Crear la VM y entrar por SSH.
2. Instalar Docker Engine y el plugin `docker compose`.
3. Clonar `opsboard-tpi-devops` en la VM.
4. Crear `deploy/azure/` a partir de `deploy/local/`:
   - copiar `compose.yml`;
   - cambiar las URLs internas solo si cambian los nombres de servicio;
   - agregar Caddy;
   - mantener las imágenes pinneadas.
5. Crear `deploy/azure/.env` desde `.env.example` y generar el token de M8:

   ```bash
   node deploy/local/generar-token-m8.mjs
   ```

6. Crear `deploy/azure/Caddyfile`:

   ```caddyfile
   g5.TU_HOST {
     reverse_proxy g5:3000
   }

   g12.TU_HOST {
     reverse_proxy g12:3006
   }

   m8.TU_HOST {
     # Solo si k6 genera QR desde GitHub Actions.
     basic_auth {
       k6 HASH_DE_LA_CLAVE
     }
     reverse_proxy m8:3000
   }

   grafana.TU_HOST {
     basic_auth {
       admin HASH_DE_LA_CLAVE
     }
     reverse_proxy grafana:3000
   }
   ```

   `TU_HOST` puede ser `IP.nip.io` o un dominio propio.

7. Levantar:

   ```bash
   docker compose --env-file deploy/azure/.env -f deploy/azure/compose.yml up -d
   ```

8. Verificar:

   ```bash
   curl -fsS https://g5.TU_HOST/health
   curl -fsS https://g12.TU_HOST/health
   curl -fsS https://grafana.TU_HOST/api/health
   ```

9. Configurar los secretos de GitHub Actions para k6:

   | Nombre | Uso |
   |---|---|
   | `BASE_URL_GRUPO5` | URL pública de G5 |
   | `BASE_URL_GRUPO12` | URL pública de G12 |
   | `JWT_SECRETO` | Mismo secreto que G5 |
   | `M8_BASE_URL` | URL pública de M8 |
   | `M8_AUTH_HEADER` | `Basic ...` si M8 está protegido |

10. Ejecutar `workflow_dispatch` del workflow k6:

    - G5: `auth_mode=hs256`, `m8_mode=real`.
    - G12: `auth_mode=demo`, `m8_mode=real`.
    - Serie: 50, 100, 500 y 1000 VUs; rampa 1m y régimen 3m.

## Seguridad

- **G12 usa `ENABLE_DEMO_AUTH=true`.** Es la decisión actual. En una URL pública permite crear viajes con `Bearer SYSTEM:<id>` sin credenciales reales. Antes de publicar hay que elegir:
  - restringir el acceso por NSG/Caddy, o
  - migrar a Keycloak.
- El token G5 → M8 no tiene firma real; solo sirve para la demo.
- El M8 solo debe exponer la ruta de generación de QR si k6 la usa. Las rutas internas de M6 no necesitan salir.
- Grafana no debe quedar sin autenticación.
- No commitear `.env`, tokens ni URLs privadas.
- No ejecutar `docker compose down -v` en Azure: borra las bases.

## Criterios de aceptación

- G5, G12 y M8 responden health.
- Un viaje G5 → M8 y uno G12 → M8 completan con QR real.
- Grafana muestra las tres métricas propias, HTTP/CPU/memoria y PostgreSQL de ambos.
- Loki y Jaeger muestran logs y trazas de ambos.
- k6 ejecuta 50/100/500/1000 VUs y guarda un JSON por corrida.
- `docs/entorno-cloud.md` queda completo: plataforma, región, CPU/RAM, disco, IP, límites, dónde corre k6.
- `resultados/comparativa.md` tiene la tabla final.

## Decisiones abiertas para la sesión de despliegue

1. Región y tamaño de VM definitivos.
2. Dominio propio o `nip.io`.
3. G12 público con demo auth restringida o Keycloak.
4. M8 público solo para generación de QR o k6 con `M8_MODE=none` y QR simulado.
5. Si las corridas formales se hacen con M8 real o aisladas para medir solo M6.
