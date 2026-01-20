#!/bin/bash
set -euo pipefail

chmod +x build_images.sh deploy_azure.sh deploy_gcp.sh

# init una vez
packer init .

echo "🧱 Build AZURE..."
packer build -only=azure-arm.ubuntu .

echo "🧱 Build GCP..."
packer build -only=googlecompute.ubuntu .

echo "🚀 Deploy Azure..."
./deploy_azure.sh

echo "🚀 Deploy GCP..."
./deploy_gcp.sh
