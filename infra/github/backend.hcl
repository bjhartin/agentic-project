# Partial backend config (no secrets): terraform init -backend-config=backend.hcl
# Another repo/root changes only these values (or passes its own file).
bucket       = "bjhartin-agentic-project-tfstate"
key          = "github/terraform.tfstate"
region       = "us-east-1"
use_lockfile = true
encrypt      = true
