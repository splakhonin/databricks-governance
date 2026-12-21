# Databricks governance

Run from the repository root with Terraform 1.5+ (1.x), Bash and jq 1.6+. Local checks need no Databricks login.

## Terraform

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
```

## Compliance checks

```bash
./scripts/check_compliance.sh sample/non_compliant.json
./scripts/check_compliance.sh sample/compliant.json
```

The first sample reports all three violations (exit 1). The second passes (exit 0). Exit 2 means the check failed to complete.

## Live check (optional)

Use an authenticated Databricks CLI profile with access to all catalog grants and identity lookups.

```bash
export DATABRICKS_CONFIG_PROFILE=finance
./scripts/check_compliance.sh --live finance_prod
```

## Permission drift

Schedule Terraform plans to detect unexpected analyst `MODIFY` grants and run the script in CI/CD for direct catalog grants. Check schema grants separately and review Databricks audit logs to see who made the change. If unauthorized, get approval before restoring `SELECT`-only access with Terraform, then verify the grants through the API and rerun the plan.
