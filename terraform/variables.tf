variable "catalog_name" {
  type    = string
  default = "finance_prod"
}

variable "groups" {
  type = object({
    owners    = string
    engineers = string
    analysts  = string
  })
  default = {
    owners    = "grp-finance-owners"
    engineers = "grp-finance-engineers"
    analysts  = "grp-finance-analysts"
  }

  validation {
    condition = alltrue([
      for name in values(var.groups) : trimspace(name) != ""
    ])
    error_message = "Group names must not be empty."
  }

  validation {
    condition = length(distinct([
      for name in values(var.groups) : lower(trimspace(name))
    ])) == 3
    error_message = "Group names must be distinct."
  }
}

variable "storage_credential_name" {
  type    = string
  default = "finance_prod_credential"
}

variable "external_location_name" {
  type    = string
  default = "finance_prod_external"
}

variable "adls_url" {
  type = string
  validation {
    condition     = can(regex("^abfss://[^/@ ]+@[a-z0-9]+\\.dfs\\.core\\.windows\\.net(/[^?#]*)?$", var.adls_url))
    error_message = "Use an ABFSS container or directory URL in Azure public cloud."
  }
}

variable "access_connector_id" {
  type = string
}
