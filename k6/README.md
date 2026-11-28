# Pruebas de carga con k6

```bash
./k6/correr.sh grupo5 2
./k6/correr.sh grupo12 2
```

- Escenarios formales: 50/100/500/1000 VUs. `2` queda para humo local.
- `AUTH_MODE`:
  - `hs256` para G5 (firma con `JWT_SECRETO`).
  - `demo` para G12 (tokens `SYSTEM:<id>`, `DRIVER:<id>`, `CLIENT:<id>`).
  - `token` para tokens pregenerados: `TOKEN_SYSTEM/DRIVER/CLIENT` + `FIXED_DRIVER_ID/FIXED_CLIENT_ID`.
- `M8_MODE`:
  - `real`: genera el QR en M8 antes de `start`.
  - `none` o `mock`: usa `QR-<tripId>`.
- `M8_BASE_URL` por defecto `http://localhost:3098`.
- Los resultados se guardan en `resultados/<grupo>/<vus>vu/` y se envían a Prometheus para los paneles de Grafana.
- No subir tokens ni URLs privadas: usar `.env` o secretos de GitHub.
