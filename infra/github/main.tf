# Repo settings managed as code. Credentials: GITHUB_TOKEN (needs repo admin) in the environment.
provider "github" {
  owner = var.owner
}

variable "owner" {
  type    = string
  default = "bjhartin"
}

variable "repository" {
  type    = string
  default = "agentic-project"
}

# Pages is published by .github/workflows/pages.yml (build_type = workflow), not from a branch.
# Private-repo Pages requires a GitHub plan that supports it.
resource "github_repository_pages" "contracts" {
  repository = github_repository.this.name
  build_type = "workflow"
}

output "pages_url" {
  value = github_repository_pages.contracts.html_url
}
