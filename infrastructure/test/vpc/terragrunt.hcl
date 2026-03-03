include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../_modules/gcp/vpc"
}

inputs = {
  project_id   = "prj-company-test-0000" # Replace with your actual test project ID
  environment  = "test"
  network_name = "vpc-test-main"

  subnets = {
    app-subnet = {
      name          = "sb-test-europe-west3-app-01"
      ip_cidr_range = "10.10.0.0/24"
      region        = "europe-west3"
    },
    db-subnet = {
      name          = "sb-test-europe-west3-db-01"
      ip_cidr_range = "10.10.1.0/24"
      region        = "europe-west3"
    }
  }
}
