# Despliegue en Azure

Stack del TP sobre una suscripción **Azure for Students**, en `eastus2`, con dos VMs:

| Recurso | Tamaño | Rol |
|---|---|---|
| `vm-app` | Standard_B4ms (4 vCPU, 16 GB) | G5, G12, M8, PostgreSQL, RabbitMQ, Redis y observabilidad |
| `vm-k6` | Standard_D2s_v3 (2 vCPU, 8 GB) | generador de carga k6, aislado del servicio |

## Exposición

| Puerto | Servicio | Alcance |
|---|---|---|
| 443 | SSH | solo IPs administrativas (`ADMIN_IPS`) |
| 3000 | G5 | Internet |
| 3001 | Grafana | Internet, con login |
| 3006 | G12 | Internet, demo auth |
| 3098, 9090, 3100, 16686, 4317/4318 | M8, Prometheus, Loki, Jaeger, OTel | solo dentro de la VNet |

No hay TLS: se decidió HTTP directo para esta entrega de 2 días. Los servicios internos no salen a Internet.

## Crear

```bash
ssh-keygen -t ed25519 -N '' -f ~/.ssh/id_ed25519   # si no existe
ADMIN_IPS="IP1 IP2" ./deploy/azure/crear.sh
```

## Levantar el stack

```bash
cp deploy/azure/.env.example deploy/azure/.env
# completar G5_JWT_SECRET, M8_SERVICE_TOKEN y GRAFANA_ADMIN_PASSWORD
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

En `vm-k6`, contra las IPs privadas de `vm-app`:

```bash
BASE_URL=http://10.20.1.10:3000 JWT_SECRETO=... M8_BASE_URL=http://10.20.1.10:3098 \
  M8_MODE=real AUTH_MODE=hs256 ./k6/correr.sh grupo5 50
```

## Costos

Con las VMs encendidas, ~USD 0,29/hora entre las dos, discos e IPs. Tres días y medio: ~USD 24.
Apagadas (`az vm deallocate`) solo quedan discos e IPs: ~USD 14,5/mes.

## Limpieza

```bash
az group delete -n rg-m6-tpi --yes --no-wait
```
