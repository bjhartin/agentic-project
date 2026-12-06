terraform {
  required_version = ">= 1.10"

  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 6.0"
    }
  }

  # Local state for now, like infra/datadog; move to a remote backend before sharing.
  backend "local" {}
}
