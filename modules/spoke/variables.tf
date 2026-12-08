variable "name" {
  type = string
}

variable "cidr" {
  type = string
}

variable "hub_vpc_id" {
  type = string
}

variable "hub_cidr" {
  type = string
}

variable "hub_route_table_id" {
  type = string
}

variable "instance_profile_name" {
  type = string
}

variable "region" {
  description = "AWS Region of the spoke, supplied by the root module at plan time."
  type        = string
}
