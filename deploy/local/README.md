# Entorno local de M6

Stack único para validar G5, G12, el M8 real del G10 y la observabilidad.

## Puesta en marcha

Desde la raíz de `opsboard-tpi-devops`:

```bash
cp deploy/local/.env.example deploy/local/.env
node deploy/local/generar-token-m8.mjs
```

Copiar el token que imprime el generador en `M8_SERVICE_TOKEN` de `deploy/local/.env`.
Después:

```bash
docker compose --env-file deploy/local/.env -f deploy/local/compose.yml up -d
```

Verificar:

```bash
curl -s http://localhost:3000/health
curl -s http://localhost:3006/health
curl -s http://localhost:3098/api/v1/health
curl -s http://localhost:3001/api/health
```

## URLs

| Qué | URL |
|---|---|
| G5 | http://localhost:3000 |
| G12 | http://localhost:3006 |
| M8 G10 | http://localhost:3098 |
| Grafana | http://localhost:3001 |
| Jaeger | http://localhost:16686 |
| Prometheus | http://localhost:9090 |
| Loki | http://localhost:3100 |

Dashboard: <http://localhost:3001/d/m6-observabilidad/m6-c2b7-viajes-y-ciclo-de-vida>

## k6

```bash
JWT_SECRETO=$(grep '^G5_JWT_SECRET=' deploy/local/.env | cut -d= -f2-) \
  ./k6/correr.sh grupo5 2

./k6/correr.sh grupo12 2
```

`correr.sh` usa `AUTH_MODE=hs256` para G5 y `demo` para G12. El QR se genera en el M8 real (`M8_MODE=real`). Para una corrida con QR simulado, usar `M8_MODE=none` y configurar el servicio con `VALIDADOR_QR=simulado` / `M8_API_URL=""`.

## Apagar

```bash
docker compose --env-file deploy/local/.env -f deploy/local/compose.yml down
```

`down -v` borra también las bases locales.

## Seguridad

- G12 usa `ENABLE_DEMO_AUTH=true`: **solo local**.
- El token de M8 no tiene firma real: **solo local**.
- En Azure, G12 debe usar Keycloak y el token de M8 debe emitirse desde el mecanismo acordado.
