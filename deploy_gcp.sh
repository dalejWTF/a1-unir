#!/bin/bash
set -euo pipefail

PROJECT="fintech-devops-daulloa"
ZONE="us-central1-a"
INSTANCE="fintech-vm"
PREFIX="fintech-img-"
TAGS="fintech-web"

echo "🧱 Buscando imagen Packer en GCP..."
IMAGE="$(gcloud compute images list \
  --project "$PROJECT" \
  --filter="name~'^${PREFIX}'" \
  --sort-by=~creationTimestamp \
  --limit=1 \
  --format='value(name)')"

if [[ -z "${IMAGE}" ]]; then
  echo "❌ No hay imagen Packer en GCP (fintech-img-*)"
  echo "➡️  Corre: ./build_images.sh"
  exit 1
fi

echo "✅ Imagen GCP: $IMAGE"

echo "🔥 (Opcional) borrando instancia previa si existe..."
gcloud compute instances delete "$INSTANCE" --project "$PROJECT" --zone "$ZONE" --quiet >/dev/null 2>&1 || true

echo "🔓 Firewall 80/22 (si no existen)..."
gcloud compute firewall-rules describe allow-http-fintech --project "$PROJECT" >/dev/null 2>&1 || \
gcloud compute firewall-rules create allow-http-fintech \
  --project "$PROJECT" --allow tcp:80 --target-tags "$TAGS"

gcloud compute firewall-rules describe allow-ssh-fintech --project "$PROJECT" >/dev/null 2>&1 || \
gcloud compute firewall-rules create allow-ssh-fintech \
  --project "$PROJECT" --allow tcp:22 --target-tags "$TAGS"

echo "🖥️ Creando VM en GCP..."
gcloud compute instances create "$INSTANCE" \
  --project "$PROJECT" \
  --zone "$ZONE" \
  --machine-type e2-medium \
  --image "$IMAGE" \
  --tags "$TAGS"

IP="$(gcloud compute instances describe "$INSTANCE" \
  --project "$PROJECT" --zone "$ZONE" \
  --format='get(networkInterfaces[0].accessConfigs[0].natIP)')"

echo "========================================"
echo "✅ GCP OK"
echo "🌐 IP: $IP"
echo "➡️  Prueba: curl http://$IP/"
echo "========================================"
