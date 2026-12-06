mock_provider "alz" {}
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      subscription_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
mock_provider "azurerm" {
  alias = "connectivity"
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}
mock_provider "azurerm" {
  alias = "management"
}
mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      subscription_id = "00000000-0000-0000-0000-000000000002"
    }
  }
}
mock_provider "azapi" {
  alias = "connectivity"
  mock_data "azapi_client_config" {
    defaults = {
      tenant_id       = "00000000-0000-0000-0000-000000000001"
      subscription_id = "00000000-0000-0000-0000-000000000003"
    }
  }
}

run "acwa_network_resource_plan" {
  command = plan
  override_module {
    target = module.virtual_wan[0].module.regions[0]
    outputs = {
      regions_by_name = {
        saudiarabiaeast = {
          zones = []
        }
      }
    }
  }
  override_module {
    target = module.virtual_wan[0].module.private_dns_zones["primary"].module.regions
    outputs = {
      regions_by_name_or_display_name = {
        saudiarabiaeast = {
          name     = "saudiarabiaeast"
          geo_code = null
        }
      }
    }
  }
  assert {
    condition     = length(module.virtual_wan) == 1 && length(module.management_resources) == 0
    error_message = "The customer profile must plan networking without enabling the monitoring module."
  }
}
mock_provider "local" {}
mock_provider "random" {}
mock_provider "time" {}

override_module {
  target = module.config.module.regions
  outputs = {
    regions_by_name = {
      saudiarabiaeast = {
        geo_code   = null
        short_name = "sae"
      }
    }
  }
}

variables {
  root_parent_management_group_id = "00000000-0000-0000-0000-000000000001"
  subscription_ids = {
    management   = "00000000-0000-0000-0000-000000000002"
    connectivity = "00000000-0000-0000-0000-000000000003"
    identity     = "00000000-0000-0000-0000-000000000004"
    security     = "00000000-0000-0000-0000-000000000005"
  }
  management_groups_enabled = false
  enable_telemetry          = false
}

run "acwa_real_starter_templating" {
  command = plan
  variables {
    connectivity_type = "none"
  }
  assert {
    condition = (
      !contains(yamldecode(file("${path.module}/lib/archetype_definitions/root_custom.alz_archetype_override.yaml")).policy_assignments_to_remove, "Deploy-SvcHealth-BuiltIn") &&
      jsondecode(local.policy_default_values.resource_group_location).value == "saudiarabiaeast" &&
      jsondecode(local.policy_default_values.resource_group_name_service_health_alerts).value == "rg-service-health-alerts-ksae" &&
      !var.management_resources_enabled &&
      contains(yamldecode(file("${path.module}/lib/archetype_definitions/root_custom.alz_archetype_override.yaml")).policy_assignments_to_remove, "Deploy-Diag-LogsCat")
    )
    error_message = "Service Health must be restored with Saudi alert resource-group mappings while workspace-backed monitoring stays excluded."
  }
  assert {
    condition = (
      !var.management_resources_enabled &&
      length(local.policy_assignments_to_modify.landingzones.policy_assignments) == 28 &&
      jsondecode(local.policy_assignments_to_modify.landingzones.policy_assignments["Enforce-GR-Compute0"].parameters.autoHotPatch).value == "Audit" &&
      local.policy_assignments_to_modify.landingzones.policy_assignments["Enforce-GR-Compute0"].enforcement_mode == "DoNotEnforce" &&
      !contains(keys(local.policy_assignments_to_modify.platform.policy_assignments), "Enforce-GR-Compute0")
    )
    error_message = "Customer audit effects must survive real starter encoding without adding Platform workload overrides or monitoring."
  }
  assert {
    condition = (
      local.virtual_wan_settings.virtual_wan.name == "vwan-acwa-ksae" &&
      local.virtual_hubs.primary.hub.address_prefix == "10.224.0.0/23" &&
      local.virtual_hubs.primary.virtual_network_gateways.vpn.scale_unit == 2 &&
      !local.virtual_hubs.primary.enabled_resources.virtual_network_gateway_vpn &&
      !local.virtual_hubs.primary.enabled_resources.private_dns_resolver &&
      !local.virtual_hubs.primary.enabled_resources.firewall &&
      !local.virtual_hubs.primary.enabled_resources.virtual_network_gateway_express_route &&
      tolist(local.virtual_hubs.primary.sidecar_virtual_network.address_space) == tolist(["10.224.8.0/21"]) &&
      local.virtual_hubs.primary.private_dns_resolver.inbound_endpoints.dns.private_ip_address == "10.224.8.132" &&
      local.virtual_hubs.primary.private_dns_resolver.subnet_name == local.virtual_hubs.primary.private_dns_resolver.inbound_endpoints.dns.subnet_name &&
      length(local.virtual_hubs.primary.routing_intents) == 0 &&
      length(local.virtual_hubs.primary.vpn_site_connections) == 0 &&
      length(local.virtual_hubs.primary.sidecar_virtual_network.subnets) == 0
    )
    error_message = "The hub VPN gateway and Resolver must remain disabled; no firewall subnet, tunnels or routing intent are provisioned."
  }
}
