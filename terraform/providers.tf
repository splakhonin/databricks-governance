terraform {
  required_version = ">= 1.5, < 2.0"

  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.80"
    }
  }
}

provider "databricks" {}
