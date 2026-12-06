terraform {
  required_version = ">= 1.10"

  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.50"
    }
  }

  # Local state for now; move to a remote backend (own key, e.g. s3://.../datadog/terraform.tfstate)
  # before sharing. State is per root so Datadog applies never lock or touch AWS state.
  backend "local" {}
}
