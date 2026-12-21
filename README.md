# Terraform

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
```

# Compliance checks

```bash
./scripts/check_compliance.sh sample/non_compliant.json
./scripts/check_compliance.sh sample/compliant.json
```
