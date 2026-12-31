variable "region" {
  type    = string
  default = "us-east-1"
}

variable "state_bucket" {
  type    = string
  default = "bjhartin-agentic-project-tfstate"
}

variable "github_owner" {
  type    = string
  default = "bjhartin"
}

variable "github_repository" {
  type    = string
  default = "agentic-project"
}

# Prefix of state keys the CI roles may touch (one key per Terraform root, e.g. github/terraform.tfstate).
variable "state_key_prefix" {
  type    = string
  default = "github/"
}

# An account has one GitHub OIDC provider; set false if it already exists.
variable "create_oidc_provider" {
  type    = bool
  default = true
}

# GitHub environment whose jobs may apply (it carries the required reviewer).
variable "apply_environment" {
  type    = string
  default = "infra"
}
