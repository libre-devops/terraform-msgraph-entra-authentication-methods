output "disabled_reasons" {
  description = "Each method turned off, by Graph's id, with the reason recorded for it."
  value       = { for k, m in local.given : local.method_ids[k] => m.disabled_reason if !m.enabled }
}

output "methods" {
  description = "Each method configured, by Graph's id, and whether it is enabled or disabled."
  value       = { for k, m in local.given : local.method_ids[k] => m.enabled ? "enabled" : "disabled" }
}

output "policy_migration_state" {
  description = "The policy's migration state, as Graph returned it after the apply. Null when the module does not manage it."
  value       = try(msgraph_update_resource.policy[0].output.policy_migration_state, null)
}
