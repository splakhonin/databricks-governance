# Finance Unity Catalog governance

The single Terraform root in `terraform/` defines access and registers an external ADLS path. The read-only Bash checker in `scripts/` scans either a snapshot from `sample/` or a live catalog. Local checks need only Bash and jq 1.6+.

## Access model

| Account group | Catalog | raw | curated |
| --- | --- | --- | --- |
| grp-finance-owners | Owner | Owner | Owner |
| grp-finance-engineers | USE_CATALOG | USE_SCHEMA, SELECT, MODIFY | USE_SCHEMA, SELECT, MODIFY |
| grp-finance-analysts | USE_CATALOG | None | USE_SCHEMA, SELECT |

Ownership includes management rights, so owners need no redundant ALL_PRIVILEGES grant. Usage opens the parent namespace. Schema data privileges flow to applicable existing and future tables. Engineers can change rows without CREATE_TABLE. Neither analysts nor engineers need direct file or credential grants.

Each [databricks_grants](https://github.com/databricks/terraform-provider-databricks/blob/main/docs/resources/grants.md) instance is authoritative for one object. Applying can remove unlisted grants, including manual admin grants. Inventory existing access, import existing resources where needed and review the plan with owners before applying. Avoid competing grant resources.

## Local verification

Initialization downloads the locked provider. Validation requires no workspace.

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
bash -n scripts/check_compliance.sh
./scripts/check_compliance.sh sample/non_compliant.json
./scripts/check_compliance.sh sample/compliant.json
```

Run the samples separately under shells that stop on errors. The first reports account users with MODIFY (UC-001), analysts with MODIFY (UC-002) and individual ownership (UC-003). The second has only catalog usage grants. Exit 0 means compliant, 1 means findings and 2 means invalid input or an incomplete scan.

## Workspace setup for live use

- Use Terraform 1.5+ (1.x) and the modern Databricks CLI with unified authentication. Target a Unity Catalog workspace with an attached metastore, managed storage and the three account groups available.
- The deployment principal needs CREATE CATALOG, CREATE STORAGE CREDENTIAL and CREATE EXTERNAL LOCATION on the metastore, permission to use the credential for location creation, and rights to assign ownership, create schemas and manage grants after transfer. Use a member of the owners group with the required privileges.
- Supply an existing Azure public cloud ADLS Gen2 container or directory and an Access Connector with a system-assigned identity. Ensure network access and [Azure RBAC](https://learn.microsoft.com/en-us/azure/databricks/connect/unity-catalog/cloud-storage/azure-managed-identities), for example Storage Blob Delegator on the account and Storage Blob Data Contributor on the target container. Use a dedicated path separate from managed storage.

From this directory, select an existing workspace profile or run the login command once to create it. Keep credentials outside the repository.

```bash
databricks auth login --host https://YOUR-WORKSPACE.azuredatabricks.net --profile finance
export DATABRICKS_CONFIG_PROFILE=finance
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Replace both placeholders in the copied file. Override defaults from variables.tf as needed. For a renamed analyst group, also export ANALYST_GROUP with its exact name.

## Live scan

```bash
./scripts/check_compliance.sh --live finance_prod
```

The profile must see catalog metadata, **all** [direct grants](https://learn.microsoft.com/en-us/azure/databricks/dev-tools/cli/reference/grants-commands) and the relevant workspace SCIM directories. Use a catalog owner with full identity lookup visibility. The script compares the owner exactly against userName, group displayName and service principal applicationId using filtered CLI lists. Missing or ambiguous matches, omitted grant arrays and additional grant pages fail with exit 2. A restricted profile may silently hide records, so verify visibility before relying on results.

Local snapshots trust the supplied owner_type and use canonical principal names and uppercase privilege names. Only explicit catalog MODIFY and USER ownership are checked. A production review also needs schema and table grants, inheritance, group membership and broad privileges such as ALL_PRIVILEGES.

## Drift response

Schedule a refreshed Terraform plan and review unexpected analyst MODIFY alongside SELECT on the affected object. Gate CI/CD on the catalog checker and require a schema-level comparison for curated drift that this checker cannot see. Investigate audit logs and change tickets with the data owner. If unauthorized, obtain approval for a corrective Terraform apply, then verify the API grants and rerun the plan and checks.
