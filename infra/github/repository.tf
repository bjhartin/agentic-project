# Existing repo: adopt with `terraform import github_repository.this agentic-project`.
# Values mirror current settings, plus delete_branch_on_merge. Rulesets (branch protection)
# are not managed yet: the GitHub API requires Pro for private repos.
resource "github_repository" "this" {
  name               = var.repository
  visibility         = "private"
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
