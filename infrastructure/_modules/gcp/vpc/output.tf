output "network_id" {
  description = "The ID of the VPC network"
  value       = google_compute_network.vpc.id
}

output "subnet_ids" {
  description = "A map of created subnet IDs"
  value       = { for k, v in google_compute_subnetwork.subnets : k => v.id }
}
