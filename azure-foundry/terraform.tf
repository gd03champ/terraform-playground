terraform {
  required_version = ">= 1.14.0"
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = ">= 1.0.0"
    }
  }
}
