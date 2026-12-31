# Existing repo: adopt with `terraform import github_repository.this agentic-project`.
# Public so Pages is free; history scanned for secrets before the switch. Rulesets (branch protection)
# can now be added (public repos support them).
resource "github_repository" "this" {
  name               = var.repository
  visibility         = var.visibility
  has_issues         = true
  has_projects       = true
  has_wiki           = false
  allow_merge_commit = true
  allow_squash_merge = true
  allow_rebase_merge = true
  allow_auto_merge   = false

  delete_branch_on_merge = true

  lifecycle {
    prevent_destroy = true
  }
}

# Least-privilege default token for workflows; workflows request more per job (see pages.yml).
resource "github_workflow_repository_permissions" "this" {
  repository                       = github_repository.this.name
  default_workflow_permissions     = "read"
  can_approve_pull_request_reviews = false
}
