terraform {
  required_version = ">=1.1.0"
}

# The wrapper module for Horizon-SDV integration.
# We will inject the networking configs produced by the VPC module into the official Google module.

module "horizon_sdv" {
  source  = "git::https://github.com/GoogleCloudPlatform/horizon-sdv.git?ref=HORIZON_RELEASE_3.0.0"

  project_id = var.project_id
  region     = var.region

  network_id = var.network_id
  subnet_ids = var.subnet_ids
  
  # Standardized tags
  labels = {
    managed-by = "terragrunt"
    component  = "horizon-sdv"
  }
}
