variable "network_name" {
  description = "The name of the VPC network"
  type        = string
}

variable "subnets" {
  description = "A map of subnets to create"
  type = map(object({
    name          = string
    ip_cidr_range = string
    region        = string
  }))
}
