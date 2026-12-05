terraform {
  required_version = ">= 1.12.0"
  required_providers {
    routeros = {
      source  = "terraform-routeros/routeros"
      version = "1.99.1"
    }
  }
}

# The provider speaks REST over the www/www-ssl service (not api/api-ssl).
# The switch needs www-ssl enabled first — see .private/MIGRATION-BRIEF.md §3.1.
# Credentials: terraform.tfvars.tpl holds op:// references that the justfile
# resolves from 1Password and passes as -var-file=<(...). With no var file,
# export ROS_USERNAME / ROS_PASSWORD instead.
provider "routeros" {
  hosturl        = var.hosturl
  username       = var.username
  password       = var.password
  insecure       = var.insecure
  ca_certificate = var.ca_certificate
}
