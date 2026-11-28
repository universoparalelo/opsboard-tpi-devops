#!/usr/bin/env bash
# Crea la infraestructura del TP en Azure for Students.
# Uso: ADMIN_IPS="1.2.3.4 5.6.7.8" ./deploy/azure/crear.sh
#
# Cuota usada: B4ms (4 vCPU, BS) + B2als_v2 (2 vCPU, Bsv2) = 6/6 regional.
# Si la suscripción no tiene cuota para B4ms, usar B2ms y aceptar menos techo.
set -euo pipefail

RG="${RG:-rg-m6-tpi}"
LOC="${LOC:-eastus2}"
ADMIN_IPS="${ADMIN_IPS:-}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/id_ed25519.pub}"
APP_SIZE="${APP_SIZE:-Standard_B4ms}"
K6_SIZE="${K6_SIZE:-Standard_B2als_v2}"
HERE="$(cd "$(dirname "$0")" && pwd)"

if [ -z "$ADMIN_IPS" ]; then
  echo "Falta ADMIN_IPS: IPs administrativas para SSH, separadas por espacio." >&2
  exit 1
fi
if [ ! -f "$SSH_KEY" ]; then
  echo "Falta la clave pública $SSH_KEY. Generar con: ssh-keygen -t ed25519 -N ''" >&2
  exit 1
fi

echo "RG=$RG LOC=$LOC APP=$APP_SIZE K6=$K6_SIZE"
az group create -n "$RG" -l "$LOC" -o none

az network vnet create -g "$RG" -n vnet-m6 -l "$LOC" \
  --address-prefixes 10.20.0.0/16 \
  --subnet-name snet-app --subnet-prefixes 10.20.1.0/24 -o none

# --- NSG app: SSH desde IPs administrativas, APIs y Grafana públicos ---
az network nsg create -g "$RG" -n nsg-app -l "$LOC" -o none
az network nsg rule create -g "$RG" --nsg-name nsg-app -n ssh-admin \
  --priority 100 --access Allow --protocol Tcp --direction Inbound \
  --source-address-prefixes $ADMIN_IPS --destination-port-ranges 22 -o none
az network nsg rule create -g "$RG" --nsg-name nsg-app -n http-g5 \
  --priority 110 --access Allow --protocol Tcp --direction Inbound \
  --source-address-prefixes Internet --destination-port-ranges 3000 -o none
az network nsg rule create -g "$RG" --nsg-name nsg-app -n http-grafana \
  --priority 120 --access Allow --protocol Tcp --direction Inbound \
  --source-address-prefixes Internet --destination-port-ranges 3001 -o none
az network nsg rule create -g "$RG" --nsg-name nsg-app -n http-g12 \
  --priority 130 --access Allow --protocol Tcp --direction Inbound \
  --source-address-prefixes Internet --destination-port-ranges 3006 -o none

# --- NSG k6: solo SSH administrativo; sin servicios públicos ---
az network nsg create -g "$RG" -n nsg-k6 -l "$LOC" -o none
az network nsg rule create -g "$RG" --nsg-name nsg-k6 -n ssh-admin \
  --priority 100 --access Allow --protocol Tcp --direction Inbound \
  --source-address-prefixes $ADMIN_IPS --destination-port-ranges 22 -o none

# --- IPs públicas estáticas ---
az network public-ip create -g "$RG" -n pip-app -l "$LOC" \
  --sku Standard --allocation-method Static -o none
az network public-ip create -g "$RG" -n pip-k6 -l "$LOC" \
  --sku Standard --allocation-method Static -o none

# --- NICs con IP privada fija ---
az network nic create -g "$RG" -n nic-app -l "$LOC" \
  --vnet-name vnet-m6 --subnet snet-app \
  --private-ip-address 10.20.1.10 \
  --network-security-group nsg-app \
  --public-ip-address pip-app -o none
az network nic create -g "$RG" -n nic-k6 -l "$LOC" \
  --vnet-name vnet-m6 --subnet snet-app \
  --private-ip-address 10.20.1.20 \
  --network-security-group nsg-k6 \
  --public-ip-address pip-k6 -o none

# --- VMs ---
az vm create -g "$RG" -n vm-app --nics nic-app \
  --image Canonical:ubuntu-24_04-lts:server:latest \
  --size "$APP_SIZE" \
  --os-disk-size-gb 64 --storage-sku StandardSSD_LRS \
  --admin-username azureuser --ssh-key-values "$SSH_KEY" \
  --custom-data "$HERE/cloud-init-app.yaml" \
  --output none

az vm create -g "$RG" -n vm-k6 --nics nic-k6 \
  --image Canonical:ubuntu-24_04-lts:server:latest \
  --size "$K6_SIZE" \
  --os-disk-size-gb 32 --storage-sku StandardSSD_LRS \
  --admin-username azureuser --ssh-key-values "$SSH_KEY" \
  --custom-data "$HERE/cloud-init-k6.yaml" \
  --output none

echo "IP app: $(az network public-ip show -g "$RG" -n pip-app --query ipAddress -o tsv)"
echo "IP k6:  $(az network public-ip show -g "$RG" -n pip-k6 --query ipAddress -o tsv)"
