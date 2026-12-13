# Every problem in the inputs that a variable validation cannot see on its own, reported together,
# and the one rule that needs the tenant: some lasting sign-in method stays on.
resource "terraform_data" "guard" {
  input = length(local.violations)

  lifecycle {
    precondition {
      condition     = length(local.violations) == 0
      error_message = "The authentication method inputs have ${length(local.violations)} problem(s):\n- ${join("\n- ", local.violations)}"
    }

    precondition {
      condition     = !local.any_disabled || length(local.lasting_methods_left_on) > 0
      error_message = "This would leave no lasting sign-in method on (${join(", ", local.lasting_methods)}), counting the tenant's current state for the methods not given. Keep at least one on, such as Microsoft Authenticator or passkeys (FIDO2)."
    }
  }
}

# The tenant's current method states, read only when a method is being turned off, so the guard can
# count the methods not given.
data "msgraph_resource" "methods_policy" {
  count = local.any_disabled ? 1 : 0

  url         = "policies/authenticationMethodsPolicy"
  api_version = var.api_version

  response_export_values = {
    configurations = "authenticationMethodConfigurations[].{id: id, state: state}"
  }

  retry = var.retry_error_message_regex == null ? null : { error_message_regex = var.retry_error_message_regex }

  timeouts {
    read = var.timeouts.read
  }
}

# Each method given, written to its configuration in the policy.
resource "msgraph_update_resource" "method" {
  for_each = local.method_bodies

  url                     = "policies/authenticationMethodsPolicy/authenticationMethodConfigurations/${each.key}"
  api_version             = var.api_version
  body                    = each.value
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = var.retry_error_message_regex == null ? null : { error_message_regex = var.retry_error_message_regex }

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [terraform_data.guard]
}

# The policy's own settings: the registration campaign and the migration state. Written after the
# methods, so a campaign never prompts for a method still being turned on.
resource "msgraph_update_resource" "policy" {
  count = length(local.policy_body) == 0 ? 0 : 1

  url                     = "policies/authenticationMethodsPolicy"
  api_version             = var.api_version
  body                    = local.policy_body
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    policy_migration_state = "policyMigrationState"
  }

  retry = var.retry_error_message_regex == null ? null : { error_message_regex = var.retry_error_message_regex }

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.method]
}
