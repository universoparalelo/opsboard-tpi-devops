# Despliegue en Azure

**Estado:** desplegado el 2026-11-28 en Azure for Students, región East US 2. Stack validado y serie k6 50/100/500/1000 completada.

**Objetivo:** llevar a Azure el mismo stack validado localmente, sin cambiar la topología: G5, G12, M8 real, PostgreSQL, RabbitMQ, Redis, OpenTelemetry, Prometheus, Loki, Jaeger y Grafana.

## Arquitectura final

Dos VMs en una VNet, sin TLS, con los servicios internos cerrados por NSG:

| Recurso | Tamaño | Rol |
|---|---|---|
| `vm-app` | Standard_B4ms (4 vCPU, 16 GB, SSD 64 GB) | G5, G12, M8, PostgreSQL, RabbitMQ, Redis y observabilidad |
| `vm-k6` | Standard_D2s_v3 (2 vCPU, 8 GB, SSD 32 GB) | generador de carga k6, aislado del servicio |

| Puerto | Servicio | Alcance |
|---|---|---|
| 443 | SSH | solo `45.238.250.0/24` |
| 3000 | G5 | Internet |
| 3001 | Grafana | Internet, con login |
| 3006 | G12 | Internet, demo auth |
| 3098, 9090, 3100, 16686, 4317/4318 | M8, Prometheus, Loki, Jaeger, OTel | solo dentro de la VNet |

IPs privadas: `vm-app` 10.20.1.10, `vm-k6` 10.20.1.20.

### Por qué estos tamaños

- Cuota real de la suscripción en East US 2: **6 vCPU regionales**, familia BS 4, familia DASv5 0.
- `Standard_D4as_v5` (el plan original) no se puede crear: cuota DASv5 en 0.
- `Standard_B4ms` usa los 4 vCPU de la familia BS y 4 de los 6 regionales.
- `Standard_D2s_v3` usa los 2 vCPU restantes, con 8 GB de RAM para el generador.
- Los SKUs B2als_v2 y B2ats_v2 no existen en East US 2, aunque la cuota de la familia figure en 10.

### SSH en 443

La red administrativa bloquea la salida al puerto 22 (verificado también contra GitHub). sshd escucha en 443 en ambas VMs y el NSG restringe el origen al /24 administrativo. No hay regla de NSG para el puerto 22: SSH solo escucha y se permite en 443.

### Swagger de G5

G5 manda `Content-Security-Policy` con `upgrade-insecure-requests`. Sobre HTTP eso hace que el navegador pida los assets de Swagger por HTTPS, que no existe, y `/docs` queda en blanco. `g5proxy` (nginx) publica G5 en 3000, proxya a `g5:3000` y quita ese header. La serie k6 se midió antes de agregar el proxy; el smoke posterior pasó sin fallas.

### Memoria de Jaeger

Jaeger all-in-one guarda las trazas en memoria. Después de la serie k6 llegó a 10,6 GB de los 16 GB de la VM. En `deploy/azure/compose.yml` quedó con `mem_limit: 2g` y `restart: unless-stopped`; los servicios de M6 nunca superaron los 180 MB.

## Crear

```bash
ssh-keygen -t ed25519 -N '' -f ~/.ssh/id_ed25519   # si no existe
ADMIN_IPS="45.238.250.0/24" ./deploy/azure/crear.sh
```

El script crea RG, VNet, subred, NSGs, IPs estáticas, NICs y las dos VMs con cloud-init. Los nombres y tamaños son variables (`RG`, `LOC`, `APP_SIZE`, `K6_SIZE`, `SSH_KEY`).

## Levantar el stack

```bash
cp deploy/azure/.env.example deploy/azure/.env
node deploy/local/generar-token-m8.mjs   # pegar en M8_SERVICE_TOKEN
# completar G5_JWT_SECRET y GRAFANA_ADMIN_PASSWORD
docker compose --env-file deploy/azure/.env -f deploy/azure/compose.yml up -d
```

Verificar:

```bash
curl -fsS http://localhost:3000/health
curl -fsS http://localhost:3006/health
curl -fsS http://localhost:3098/api/v1/health
curl -fsS http://localhost:3001/api/health
```

## k6

Corre en `vm-k6` con el binario local v2.4.0 y escribe métricas a Prometheus por la IP privada:

```bash
set -a; . deploy/azure/.env; set +a
JWT_SECRETO="$G5_JWT_SECRET" RAMPA=1m DURACION=3m ./k6/correr-azure.sh grupo5 50
RAMPA=1m DURACION=3m ./k6/correr-azure.sh grupo12 50
```

Resultados en `resultados/grupo{5,12}/<N>vu/`. Resumen comparativo: [`resultados/comparativa.md`](../resultados/comparativa.md).

## Seguridad

- **G12 usa `ENABLE_DEMO_AUTH=true`.** En una URL pública permite crear viajes con `Bearer SYSTEM:<id>` sin credenciales reales. Es la decisión tomada para la entrega; está documentada como riesgo.
- El token G5 → M8 no tiene firma real; solo sirve para la demo.
- Grafana no es anónima: usuario `admin` y password propio. Las credenciales no se commitean.
- M8, Prometheus, Loki, Jaeger y el collector no tienen exposición externa.
- Sin TLS: el tráfico de las APIs viaja sin cifrar. Aceptado para un entorno de prueba de 2 días con datos ficticios.
- No commitear `.env`, tokens ni URLs privadas.
- No ejecutar `docker compose down -v` en Azure salvo que se quiera borrar las bases.

## Costos

| Concepto | USD/h |
|---|---:|
| `vm-app` Standard_B4ms | 0,166 |
| `vm-k6` Standard_D2s_v3 | 0,096 |
| Discos e IPs estáticas | ~0,03 |
| **Total encendido** | **~0,29** |

Tres días y medio encendido: ~USD 24. Con las VMs apagadas quedan ~USD 0,03/h de discos e IPs.

Crédito Azure for Students: USD 100 con spending limit On. Consumo previo registrado al 28/11: USD 13,47 (casi todo el App Service `ChatBot-RAG-HJ`, ~USD 0,49/día).

## Limpieza

```bash
az group delete -n rg-m6-tpi --yes --no-wait
```

Borrar el grupo elimina VMs, discos, IPs y redes. No hay datos que conservar.

## Criterios de aceptación

- [x] G5, G12, M8 y Grafana responden health.
- [x] Un viaje G5 → M8 y uno G12 → M8 completan con QR real (smoke de 2 VUs desde `vm-k6`).
- [x] Grafana muestra las tres métricas propias, HTTP/CPU/memoria y PostgreSQL de ambos.
- [x] Loki y Jaeger muestran logs y trazas de ambos (`m6-grupo5`, `m6-grupo12`).
- [x] k6 ejecuta 50/100/500/1000 VUs y guarda un JSON por corrida.
- [x] `docs/entorno-cloud.md` completo.
- [x] `resultados/comparativa.md` con la tabla final.
- [ ] Borrar el entorno el martes 1/12.
