#!/bin/bash
set -euo pipefail

# Cambia a true si quieres borrar también las imágenes
DELETE_IMAGES="${DELETE_IMAGES:-false}"

echo "🧹 Limpieza Azure (deploy RG)..."
az group delete -n FINTECHDEVOPS --yes --no-wait || true

if [[ "$DELETE_IMAGES" == "true" ]]; then
  echo "🧨 Limpieza Azure (images RG)..."
  az group delete -n FINTECHDEVOPS-IMAGES --yes --no-wait || true
fi

echo "🧹 Limpieza GCP (VM)..."
gcloud compute instances delete fintech-vm --zone us-central1-a --quiet || true

if [[ "$DELETE_IMAGES" == "true" ]]; then
  echo "🧨 Limpieza GCP (firewall rules)..."
  gcloud compute firewall-rules delete allow-http-fintech allow-ssh-fintech --quiet || true

  echo "🧨 Limpieza GCP (images fintech-img-*)..."
  imgs=$(gcloud compute images list --filter="name~'^fintech-img-'" --format="value(name)" || true)
  for i in $imgs; do
    gcloud compute images delete "$i" --quiet || true
  done
fi

echo "✅ Limpieza enviada. (Algunas eliminaciones corren en background del proveedor)"
