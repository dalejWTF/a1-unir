packer {
  required_plugins {
    azure = {
      source  = "github.com/hashicorp/azure"
      version = ">= 1.4.0"
    }
    googlecompute = {
      source  = "github.com/hashicorp/googlecompute"
      version = ">= 1.0.0"
    }
  }
}

variable "prefix" {
  type    = string
  default = "fintech"
}

variable "azure_location" {
  type    = string
  default = "eastus"
}

variable "azure_image_rg" {
  type    = string
  default = "FINTECHDEVOPS-IMAGES"
}

variable "gcp_project" {
  type    = string
  default = "fintech-devops-daulloa"
}

variable "gcp_zone" {
  type    = string
  default = "us-central1-a"
}

########################
# AZURE BUILDER
########################
source "azure-arm" "ubuntu" {
  use_azure_cli_auth = true
  os_type            = "Linux"

  image_publisher = "Canonical"
  image_offer     = "0001-com-ubuntu-server-jammy"
  image_sku       = "22_04-lts"

  location                         = var.azure_location
  managed_image_resource_group_name = var.azure_image_rg
  managed_image_name               = "${var.prefix}-img-{{timestamp}}"

  vm_size = "Standard_D2s_v3"
}

########################
# GCP BUILDER
########################
source "googlecompute" "ubuntu" {
  project_id              = var.gcp_project
  zone                    = var.gcp_zone
  source_image_family     = "ubuntu-2204-lts"
  source_image_project_id = ["ubuntu-os-cloud"]

  ssh_username = "packer"

  image_name   = "${var.prefix}-img-{{timestamp}}"
  machine_type = "e2-medium"
}

########################
# BUILD
########################
build {
  sources = [
    "source.azure-arm.ubuntu",
    "source.googlecompute.ubuntu"
  ]

  provisioner "shell" {
    script = "setup.sh"
    execute_command = "chmod +x {{ .Path }}; sudo -H bash '{{ .Path }}'"
  }

}
