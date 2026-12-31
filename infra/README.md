# Infrastructure

Independent Terraform roots, each with its own state, so a change only plans/applies what it touches:

| Root | Scope | Needs |
|---|---|---|
| `infra/datadog` | Monitors, dashboards, SLOs | `DD_API_KEY`, `DD_APP_KEY` |
| `infra/github` | Repo settings (state in S3) | `GITHUB_TOKEN` (repo admin), AWS credentials |
| `infra/bootstrap` | State bucket + CI OIDC roles (local state) | AWS credentials |

Rules: no cross-root resource references; share facts via variables, SSM parameters or `terraform_remote_state` (read-only).
Run from a root: `terraform init && terraform plan`. CI should run only the roots whose paths changed.

## infra/github
Repo settings as code (repo options, workflow permissions, Pages). Needs `GITHUB_TOKEN` with repo admin.
Inputs: `owner`, `repository`, `visibility` (variables.tf); backend in `backend.hcl` (S3, native locking, no DynamoDB).
Init: `terraform init -backend-config=backend.hcl`.
Fresh repo: `terraform import github_repository.this <name>`, then `terraform plan`.

### State migration (one-time, from local state)
1. `infra/bootstrap`: `terraform init && terraform apply` (AWS creds; creates the bucket and the plan/apply OIDC roles).
2. In the directory holding the existing local `terraform.tfstate` (gitignored): `terraform init -migrate-state -backend-config=backend.hcl` and answer yes.
3. `terraform plan` must show no changes; then delete the local `terraform.tfstate*` files.

Applied: bucket `bjhartin-agentic-project-tfstate` (us-east-1); CI roles `arn:aws:iam::624205428500:role/agentic-project-tf-plan` (PR plans, read-only, use `-lock=false`) and `...-tf-apply` (apply from the `infra` environment). `infra/github` state is migrated to `s3://bjhartin-agentic-project-tfstate/github/terraform.tfstate`.

The apply role trusts any job running in the `infra` GitHub environment, so that environment must have a required reviewer and be restricted to `main` (created with the apply workflow, not here). The apply role can delete only `*.tflock` objects, never state.
