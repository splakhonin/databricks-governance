# Databricks governance

Terraform sets up the `finance_prod` catalog, two schemas and an external ADLS Gen2 location.
A read-only Bash script checks catalog access using sample JSON or a live Databricks workspace.

## Run locally

Run these commands from the repository root. No Azure or Databricks login is needed.

**Check the samples** with Bash and jq 1.6+.

```bash
./scripts/check_compliance.sh sample/non_compliant.json
./scripts/check_compliance.sh sample/compliant.json
```

The first sample should report all three risks and exit with **1**. The second should print **COMPLIANT** and exit with **0**. Exit **2** means the check could not finish.

| Check | Risk |
| --- | --- |
| UC-001 · Critical | `account users` has `MODIFY` |
| UC-002 · High | `grp-finance-analysts` has `MODIFY` |
| UC-003 · High | An individual owns the catalog |

**Validate Terraform** with Terraform 1.5 or later in the 1.x series. The first command downloads the provider.

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
```

## Who can access the data?

| Account group | raw | curated |
| --- | --- | --- |
| grp-finance-owners | Owner | Owner |
| grp-finance-engineers | Read and write | Read and write |
| grp-finance-analysts | No access | Read only |

Owners manage the catalog and both schemas through ownership. Engineers can edit table data without `CREATE_TABLE`. Analysts can read only curated data. Both groups get the required catalog and schema usage privileges.

## Check a live catalog

Use an existing Databricks CLI profile or replace the workspace URL and sign in once.

```bash
databricks auth login --host https://YOUR-WORKSPACE.azuredatabricks.net --profile finance
export DATABRICKS_CONFIG_PROFILE=finance
./scripts/check_compliance.sh --live finance_prod
```

The profile must see all direct catalog grants and be able to look up users, groups and service principals. The script exits with **2** if it cannot identify the owner uniquely or if more grant pages remain.

**Scope:** The script checks direct catalog grants and ownership only. It skips schema and table grants, inherited access, group membership and `ALL_PRIVILEGES`.

## Configure Terraform for a workspace

1. Use a Unity Catalog metastore with managed storage and the three account groups above.
2. Give the Access Connector's system-assigned identity [Azure RBAC access](https://learn.microsoft.com/en-us/azure/databricks/connect/unity-catalog/cloud-storage/azure-managed-identities) to the target ADLS Gen2 container.
3. Copy `terraform/terraform.tfvars.example` to `terraform/terraform.tfvars`. Set the ADLS URL and connector ID. If you rename the analysts group, export `ANALYST_GROUP` with the same name.
4. Use a deployment identity that can create the catalog, storage credential and external location. It must still be able to create schemas and manage grants after transferring ownership.

**Review the plan before applying.** Terraform manages the full list of grants on each catalog and schema. An apply can remove permissions granted manually.

## What if analysts gain MODIFY?

Schedule regular Terraform plans to detect unexpected grants. Run the catalog check in CI/CD and check schema grants separately for changes to `curated`. Review audit logs and change tickets with the data owner. If the change was unauthorized, get approval before applying the Terraform fix, then verify the grants through the API and rerun the plan.
