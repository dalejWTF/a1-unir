#!/bin/bash
set -euo pipefail

AZ_LOC="eastus"
AZ_IMG_RG="FINTECHDEVOPS-IMAGES"

echo "📦 Asegurando RG de imágenes en Azure: $AZ_IMG_RG ($AZ_LOC)"
az group create -n "$AZ_IMG_RG" -l "$AZ_LOC" >/dev/null

echo "🧱 Packer init..."
packer init .

echo "🧱 Packer build (Azure + GCP)..."
packer build .
