# Entorno cloud

Despliegue del **2026-11-28** en Azure for Students. Detalle operativo: [`despliegue-azure.md`](despliegue-azure.md).

| Dato | Grupo 5 | Grupo 12 |
|---|---|---|
| Plataforma (backend) | VM Azure `Standard_B4ms` + Docker Compose | Misma VM y mismo compose |
| Región | East US 2 | East US 2 |
| Recursos (CPU/RAM) | 4 vCPU / 16 GB compartidos con G12, M8 y observabilidad | Ídem |
| Disco | 64 GB Standard SSD | Ídem |
| Base de datos y límite de conexiones | PostgreSQL 16 en contenedor (`g5db`), default del servicio | PostgreSQL 16 en contenedor (`g12db`) |
| URL pública | `http://172.177.115.88:3000` | `http://172.177.115.88:3006` |
| Límites del plan / costo | Azure for Students, USD 100 de crédito, spending limit On. VM app USD 0,166/h; VM k6 USD 0,096/h; discos e IPs ~USD 0,03/h | Ídem |
| Dónde corre k6 y con qué recursos | VM `Standard_D2s_v3` (2 vCPU, 8 GB), misma VNet, sin pasar por Internet. CPU máxima medida: 43 % | Ídem |
| Observabilidad | Grafana `http://172.177.115.88:3001` con login; Prometheus, Loki, Jaeger y OTel internos | Ídem |

## Notas

- **Sin TLS.** Se decidió HTTP directo para esta entrega de 2 días, con servicios internos cerrados por NSG y Grafana con password. El tráfico de las APIs viaja sin cifrar; no hay datos reales.
- **G12 con demo auth.** `ENABLE_DEMO_AUTH=true` en una URL pública permite crear viajes con `Bearer SYSTEM:<id>`. Riesgo aceptado y documentado.
- **k6 separado del servicio.** El enunciado lo permite si se documenta y se verifica que no limita. `vm-k6` nunca superó 43 % de CPU; el generador no fue el cuello de botella.
- **Serie acumulativa.** Las bases y la telemetría no se reiniciaron entre corridas. La memoria de `vm-app` creció de 2,7 GB a 12,7 GB.
- **Ciclo de vida.** Entorno levantado el sábado 28/11 y borrado el martes 1/12 para no consumir el crédito.
- **Costo estimado.** ~USD 0,26/hora con ambas VMs encendidas (~USD 22 por 3,5 días), más ~USD 0,03/h de discos e IPs.
