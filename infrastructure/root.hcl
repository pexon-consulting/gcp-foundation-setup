# ---------------------------------------------------------------------------------------------------------------------
# TERRAGRUNT CONFIGURATION
# This is the root terragrunt.hcl file. It dynamically generates the provider and backend
# configurations for all environments, keeping the code DRY.
# ---------------------------------------------------------------------------------------------------------------------

terraform_binary = "tofu"

# ---------------------------------------------------------------------------------------------------------------------
# STATE MANAGEMENT
# Extracts the STATE_BUCKET from the CI/CD pipeline environment variable
# ---------------------------------------------------------------------------------------------------------------------
remote_state {
  backend = "gcs"
  config = {
    bucket = get_env("STATE_BUCKET")
    prefix = "env/${path_relative_to_include()}"
  }
  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# GLOBAL PARAMETERS
# These variables apply to all configurations in this subfolder.
# ---------------------------------------------------------------------------------------------------------------------
inputs = {
  region = "europe-west3"
}

# ---------------------------------------------------------------------------------------------------------------------
# PROVIDER GENERATION
# Generate the GCP provider configuration dynamically
# ---------------------------------------------------------------------------------------------------------------------
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
terraform {
  required_version = ">= 1.1.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region

  default_labels = {
    environment = var.environment
    managed-by  = "terragrunt"
    engine      = "opentofu"
    cost-center = "devops-platform"
    owner       = "infrastructure-team"
    repository  = "gcp-infrastructure"
  }
}
EOF
}
