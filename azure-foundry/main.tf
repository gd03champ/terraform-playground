provider "azapi" {
  subscription_id = var.subscription_id
}

# creating resource group
resource "azapi_resource" "rg" {
  type     = "Microsoft.Resources/resourceGroups@2022-09-01"
  name     = "devops-test"
  location = var.location
}

resource "azapi_resource" "ai_foundry" {
  type                      = "Microsoft.CognitiveServices/accounts@2025-06-01"
  name                      = "devopstest-aifoundryhub"
  parent_id                 = azapi_resource.rg.id
  location                  = var.location
  schema_validation_enabled = false

  body = {
    kind = "AIServices"
    sku = {
      name = "S0"
    }
    identity = {
      type = "SystemAssigned"
    }

    properties = {
      # support both Entra ID and API Key authentication for Cognitive Services account
      disableLocalAuth = false

      allowProjectManagement = true
      customSubDomainName    = "devopstest-aifoundryhub"

      # Firewall

      # must be enabled to allow the IP rules to work
      publicNetworkAccess = "Enabled"

      networkAcls = {
        defaultAction = "Deny"
        ipRules       = local.whitelist_ips

        # If you Azure internal subnets is needed (e.g. Staging VNET in Azure)
        virtualNetworkRules = []
      }
    }
  }
}

resource "azapi_resource" "aifoundry_deployment_gpt_4o" {
  type      = "Microsoft.CognitiveServices/accounts/deployments@2023-05-01"
  name      = "gpt-4o"
  parent_id = azapi_resource.ai_foundry.id
  depends_on = [
    azapi_resource.ai_foundry
  ]

  body = {
    sku = {
      name     = "GlobalStandard"
      capacity = 1
    }
    properties = {
      model = {
        format  = "OpenAI"
        name    = "gpt-4o"
        version = "2024-11-20"
      }
    }
  }
}
