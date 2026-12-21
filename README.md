# Terraform

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
```

# Compliance checks

```bash
bash -n scripts/check_compliance.sh

./scripts/check_compliance.sh sample/non_compliant.json
echo $?  # Expected: 1

./scripts/check_compliance.sh sample/compliant.json
echo $?  # Expected: 0
```

# Live check (optional, requires an authenticated Databricks CLI profile)

```bash
export DATABRICKS_CONFIG_PROFILE=finance
./scripts/check_compliance.sh --live finance_prod
```

# Permission drift

I would schedule Terraform plans to detect unexpected `MODIFY` grants and use the compliance script as a CI/CD gate for direct catalog grants. For schema-level drift, I would check the schema grants separately and review Databricks audit logs to see who granted `MODIFY` to analysts. If the change was unauthorized, I would get approval before applying the Terraform fix, then verify read-only access through the API and rerun the plan.
