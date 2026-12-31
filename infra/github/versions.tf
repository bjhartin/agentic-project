terraform {
  required_version = ">= 1.10"

  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 6.0"
    }
  }

  # Remote state (S3, native lock file); bucket/key/region come from backend.hcl, see infra/README.md.
  backend "s3" {}
}
