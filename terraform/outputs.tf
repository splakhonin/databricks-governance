output "catalog_name" {
  value = databricks_catalog.finance.name
}

output "schema_names" {
  value = [for schema in databricks_schema.finance : schema.name]
}

output "storage_credential_name" {
  value = databricks_storage_credential.finance.name
}

output "external_location_name" {
  value = databricks_external_location.finance.name
}
