# Entorno integrado (versión mínima)

Es independiente de `deploy/` (el stack de Azure de Mariano, que no se toca): usa los mismos puertos 3000/3001/3098, así que **no correr los dos en el mismo servidor**.

Un solo `docker-compose.yml` que levanta, en el servidor, los módulos que **ya publicaron imagen en GHCR** (uno por módulo) más Keycloak y la observabilidad del equipo.

| Módulo | Grupo | Imagen | Puerto |
|---|---|---|---|
| M1 Keycloak | cátedra | `quay.io/keycloak/keycloak:23.0.6` | 8080 |
| M2 Clientes | G17 | `ghcr.io/frre-ds/2026-17-tpi-api` | 8082 |
| M3 Conductores | G15 | `ghcr.io/frre-ds/conductores-grupo15` | 8083 |
| M4 Ubicación | G03 | `ghcr.io/frre-ds/m4-g03` | 8010 |
| M6 Viajes (otro grupo) | G12 | `ghcr.io/frre-ds/m6-viajes-g12` (+ Postgres propio) | 3006 |
| M7 Tarifas y pagos | G11 | `ghcr.io/frre-ds/2026-11-tpi/m7-grupo11` (+ MySQL propio) | 8087 |
| **M6 Viajes** | **G05 (nosotros)** | `ghcr.io/frre-ds/m6-viajes` | 3000 |
| M8 Notificaciones | G10 | `ghcr.io/frre-ds/2026-10-tpi-backend` (misma imagen que `deploy/azure`) | 3098 |
| M9 Reservas | G09 | `ghcr.io/frre-ds/m9_g9` | 8084 |

Observabilidad: Grafana `:3001`, Jaeger `:16686`, Prometheus `:9090`, Collector OTLP `:4317/:4318`. RabbitMQ consola `:15672`.
Fuera por ahora (sin imagen publicada): **M5** (G04 y G13 solo construyen la imagen en CI, no la publican en GHCR). M6 valida el QR contra el M8 real (`VALIDADOR_QR=m8`). Suman cuando publiquen.

## Levantar

```bash
git clone --depth 1 https://github.com/FRRe-DS/2026-TPI.git /tmp/catedra
mkdir -p keycloak && cp -r /tmp/catedra/keycloak/realm-config keycloak/   # realm ds-2026-realm
cp .env.example .env     # completar secretos (openssl rand -base64 24); PUBLIC_HOST = IP/dominio del servidor
docker compose pull && docker compose up -d
docker compose ps
```

## Generar usuarios virtuales (k6)

Desde la raíz del repo, en el servidor (usa Docker, no hace falta instalar k6):

```bash
./k6/demo-integrado.sh grupo5 50      # una corrida, solo G5
./k6/demo-integrado.sh grupo12 50     # solo G12
./k6/demo-integrado.sh ambos 100      # G5 y G12 a la vez (100 VUs cada uno)
RAMPA=10s DURACION=30s ./k6/demo-integrado.sh ambos 2   # humo rápido antes de la demo
./k6/serie-integrado.sh               # serie completa 50/100/500/1000 con tabla (GRUPOS="grupo5 grupo12" para ambos)
```

En Grafana (`:3001`) la variable **Servicio** filtra G5, G12 o ambos.

## Qué está verificado y qué no

- Verificado: el compose valida (`docker compose config`) y las imágenes de los módulos se descargan de GHCR sin login.
- **No probado de punta a punta**: todavía no se levantó. Los puntos que probablemente haya que ajustar al primer arranque:
  1. **M3 (G15)**: usa su propio Keycloak (realm `m3`); acá apunta al realm de la cátedra y puede no tener su cliente. Los comandos de migración (`alembic ...`) los tomé de su compose.
  2. **M4 (G03)**: su imagen no incluye `alembic/`, así que las migraciones no corren solas; si falla la base, hay que pedirle a G03 cómo inicializarla.
  3. **M9 (G09)**: arranca con `AUTH_HABILITADA=false` y su esquema se carga desde `modulos/m9/schema.sql` (copiado de su repo).
  4. **M7 (G11)**: usa MySQL (no Postgres), por eso hay un `mysql-m7` aparte; el esquema sale de `modulos/m7/schema.sql`. Publica en el exchange `transporte.eventos` (el resto usa `movilidad.eventos`) y arranca con `AUTH_DISABLED=true`. M6 sigue con `REGISTRO_TARIFA=ninguno`.
  5. **Keycloak**: `KC_HOSTNAME` fija el emisor de los tokens; en el servidor tiene que ser el host real (`PUBLIC_HOST`).
- Telemetría: solo **M6 (G05)** está instrumentado con nuestra convención. Los demás exportan OTLP únicamente si ellos mismos lo implementaron (`OTEL_*` ya está seteado); si no, se ven solo sus logs y métricas de contenedor.
- `latest` cambia sin aviso: para una medición reproducible, fijar `M*_TAG` a una versión.
