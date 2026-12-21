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
