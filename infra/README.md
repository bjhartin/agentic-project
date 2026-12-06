# Infrastructure

Independent Terraform roots, each with its own state, so a change only plans/applies what it touches:

| Root | Scope | Needs |
|---|---|---|
| `infra/datadog` | Monitors, dashboards, SLOs | `DD_API_KEY`, `DD_APP_KEY` |
| `infra/aws` (later) | AWS resources | AWS credentials |

Rules: no cross-root resource references; share facts via variables, SSM parameters or `terraform_remote_state` (read-only).
Run from a root: `terraform init && terraform plan`. CI should run only the roots whose paths changed.
