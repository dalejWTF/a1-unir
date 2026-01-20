#!/bin/bash
set -euo pipefail

SUBSCRIPTION_ID="e171c21d-230a-48ec-9415-ad8157ff4ae2"
LOCATION="eastus"

RESOURCE_GROUP="FINTECHDEVOPS"
IMAGE_RG="FINTECHDEVOPS-IMAGES"
PREFIX="fintech"

VM_NAME="fintech-vm"
ADMIN_USER="azureuser"

VNET_NAME="fintech-vnet"
SUBNET_NAME="fintech-subnet"
NSG_NAME="fintech-nsg"
NIC_NAME="fintech-nic"
PUBLIC_IP_NAME="fintech-ip"

ADDRESS_PREFIX="10.0.0.0/16"
SUBNET_PREFIX="10.0.1.0/24"

SSH_PUBKEY_PATH="$HOME/.ssh/id_rsa.pub"

# tamaños a probar (en orden)
SIZES=("Standard_B1s" "Standard_B1ms" "Standard_B2s" "Standard_D2s_v3" "Standard_DS1_v2")

az account set --subscription "$SUBSCRIPTION_ID"

echo "🔥 Re-creando RG de deploy: $RESOURCE_GROUP"
az group delete -n "$RESOURCE_GROUP" --yes --no-wait || true
while az group exists -n "$RESOURCE_GROUP" | grep -qi true; do sleep 10; done
az group create -n "$RESOURCE_GROUP" -l "$LOCATION" >/dev/null

echo "🌐 VNet/Subnet..."
az network vnet create -g "$RESOURCE_GROUP" -n "$VNET_NAME" \
  --address-prefix "$ADDRESS_PREFIX" \
  --subnet-name "$SUBNET_NAME" --subnet-prefix "$SUBNET_PREFIX" >/dev/null

echo "🔐 NSG..."
az network nsg create -g "$RESOURCE_GROUP" -n "$NSG_NAME" -l "$LOCATION" >/dev/null
az resource wait --exists -g "$RESOURCE_GROUP" -n "$NSG_NAME" \
  --resource-type "Microsoft.Network/networkSecurityGroups" --timeout 300

echo "🔓 Reglas 22/80..."
az network nsg rule create -g "$RESOURCE_GROUP" --nsg-name "$NSG_NAME" \
  -n Allow-SSH --priority 1000 --access Allow --protocol Tcp --direction Inbound \
  --destination-port-ranges 22 >/dev/null

az network nsg rule create -g "$RESOURCE_GROUP" --nsg-name "$NSG_NAME" \
  -n Allow-HTTP --priority 1010 --access Allow --protocol Tcp --direction Inbound \
  --destination-port-ranges 80 >/dev/null

echo "🌍 Public IP..."
az network public-ip create -g "$RESOURCE_GROUP" -n "$PUBLIC_IP_NAME" \
  -l "$LOCATION" --sku Standard --allocation-method Static >/dev/null

echo "🔌 NIC..."
az network nic create -g "$RESOURCE_GROUP" -n "$NIC_NAME" -l "$LOCATION" \
  --vnet-name "$VNET_NAME" --subnet "$SUBNET_NAME" \
  --network-security-group "$NSG_NAME" \
  --public-ip-address "$PUBLIC_IP_NAME" >/dev/null

echo "🧱 Buscando imagen Packer en $IMAGE_RG..."
IMAGE_ID="$(az image list -g "$IMAGE_RG" \
  --query "sort_by([?starts_with(name, '${PREFIX}-img-')], &name)[-1].id" -o tsv || true)"

if [[ -z "${IMAGE_ID}" ]]; then
  echo "❌ No existe imagen Packer en RG: $IMAGE_RG"
  echo "➡️  Corre: ./build_images.sh"
  exit 1
fi

echo "✅ Imagen: $IMAGE_ID"

try_create_vm() {
  local size="$1"
  echo "🖥️ Intentando VM size: $size"
  set +e
  OUT="$(az vm create -g "$RESOURCE_GROUP" -n "$VM_NAME" -l "$LOCATION" \
    --image "$IMAGE_ID" \
    --size "$size" \
    --admin-username "$ADMIN_USER" \
    --ssh-key-values "$SSH_PUBKEY_PATH" \
    --nics "$NIC_NAME" \
    --custom-data cloud-init-min.yml \
    -o json 2>&1)"
  RC=$?
  set -e

  if [[ $RC -eq 0 ]]; then return 0; fi
  if echo "$OUT" | grep -qiE "SkuNotAvailable|Capacity Restrictions"; then
    echo "⚠️ Sin capacidad para $size. Probando otro..."
    return 2
  fi
  echo "$OUT"
  return 1
}

OK=0
for s in "${SIZES[@]}"; do
  if try_create_vm "$s"; then
    OK=1
    VM_SIZE="$s"
    break
  else
    [[ $? -eq 2 ]] && continue
    exit 1
  fi
done

if [[ $OK -ne 1 ]]; then
  echo "❌ No hubo capacidad en tamaños: ${SIZES[*]}"
  exit 1
fi

PUBLIC_IP="$(az network public-ip show -g "$RESOURCE_GROUP" -n "$PUBLIC_IP_NAME" --query ipAddress -o tsv)"

echo "========================================"
echo "✅ AZURE OK"
echo "📏 SIZE: $VM_SIZE"
echo "🌐 IP: $PUBLIC_IP"
echo "➡️  Prueba: curl http://$PUBLIC_IP/"
echo "========================================"
