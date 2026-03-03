include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../_modules/gcp/horizon-sdv"
}

dependency "vpc" {
  config_path = "../vpc"

  mock_outputs = {
    network_id = "projects/mock-project/global/networks/mock-vpc"
    subnet_ids = {
      app-subnet = "projects/mock-project/regions/europe-west3/subnetworks/mock-app-subnet"
    }
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

inputs = {
  project_id  = "prj-company-test-0000"
  region      = "europe-west3"

  network_id  = dependency.vpc.outputs.network_id
  subnet_ids  = dependency.vpc.outputs.subnet_ids
}
