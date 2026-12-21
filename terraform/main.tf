resource "databricks_catalog" "finance" {
  name  = var.catalog_name
  owner = var.groups.owners
}

resource "databricks_schema" "finance" {
  for_each     = toset(["raw", "curated"])
  catalog_name = databricks_catalog.finance.name
  name         = each.key
  owner        = var.groups.owners
}

resource "databricks_grants" "catalog" {
  catalog = databricks_catalog.finance.name

  grant {
    principal  = var.groups.engineers
    privileges = ["USE_CATALOG"]
  }

  grant {
    principal  = var.groups.analysts
    privileges = ["USE_CATALOG"]
  }
}

resource "databricks_grants" "schema" {
  for_each = databricks_schema.finance
  schema   = each.value.id

  grant {
    principal  = var.groups.engineers
    privileges = ["USE_SCHEMA", "SELECT", "MODIFY"]
  }

  dynamic "grant" {
    for_each = each.key == "curated" ? [var.groups.analysts] : []
    content {
      principal  = grant.value
      privileges = ["USE_SCHEMA", "SELECT"]
    }
  }
}

resource "databricks_storage_credential" "finance" {
  name = var.storage_credential_name
  azure_managed_identity {
    access_connector_id = var.access_connector_id
  }
}

resource "databricks_external_location" "finance" {
  name            = var.external_location_name
  url             = var.adls_url
  credential_name = databricks_storage_credential.finance.name
}
