# Inputs for the repository to manage; set via -var / tfvars to reuse this root for another repo.
variable "owner" {
  type    = string
  default = "bjhartin"
}

variable "repository" {
  type    = string
  default = "agentic-project"
}

variable "visibility" {
  type    = string
  default = "public"
}
