include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../_modules/gcp/vpc"
}

inputs = {
  project_id   = "prj-company-prod-0000" # Replace with your actual prod project ID
  environment  = "prod"
  network_name = "vpc-prod-main"

  subnets = {
    app-subnet = {
      name          = "sb-prod-europe-west3-app-01"
      ip_cidr_range = "10.20.0.0/24"
      region        = "europe-west3"
    },
    db-subnet = {
      name          = "sb-prod-europe-west3-db-01"
      ip_cidr_range = "10.20.1.0/24"
      region        = "europe-west3"
    }
  }
}
