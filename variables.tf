variable "api_version" {
  description = "Microsoft Graph API version for every call. The authentication methods policy and every method this module manages are in v1.0."
  type        = string
  default     = "v1.0"

  validation {
    condition     = contains(["beta", "v1.0"], var.api_version)
    error_message = "api_version must be beta or v1.0."
  }
}

variable "methods" {
  description = <<DESC
Authentication methods to configure, each optional; a method left out is left as it is in the
tenant. Every method takes:

- enabled: whether users can register and use it. Turning one off is a recorded decision, so it
  needs disabled_reason, which the outputs repeat.
- include_groups: who it is for, all_users (the default) or group object ids.
- exclude_groups: group object ids it is not for.

and some take settings of their own:

- email: external_users_can_use_email_otp (default, enabled or disabled).
- fido2 (passkeys): self_service_registration, and key_restrictions to allow or block key models by
  AAGUID. In a tenant moved to passkey profiles, set restrictions in the profiles instead.
- microsoft_authenticator: authentication_mode (any, push or deviceBasedPush, which is passwordless
  only), and show_app_name and show_location (default, enabled or disabled), given together.
- sms: usable_for_sign_in, which lets a phone number be the whole sign-in.
- temporary_access_pass: default_lifetime_minutes, minimum_lifetime_minutes and
  maximum_lifetime_minutes (10 to 43200), default_length (8 to 48) and usable_once.
- voice: office_phone_allowed.

Each method given is written whole: a setting of its own left out is not sent, so it keeps its
value, but the groups are always written.
DESC
  type = object({
    email = optional(object({
      enabled                          = bool
      disabled_reason                  = optional(string)
      include_groups                   = optional(list(string), ["all_users"])
      exclude_groups                   = optional(list(string), [])
      external_users_can_use_email_otp = optional(string)
    }))
    fido2 = optional(object({
      enabled                   = bool
      disabled_reason           = optional(string)
      include_groups            = optional(list(string), ["all_users"])
      exclude_groups            = optional(list(string), [])
      self_service_registration = optional(bool)
      key_restrictions = optional(object({
        enforced         = bool
        enforcement_type = string
        aaguids          = list(string)
      }))
    }))
    hardware_oath = optional(object({
      enabled         = bool
      disabled_reason = optional(string)
      include_groups  = optional(list(string), ["all_users"])
      exclude_groups  = optional(list(string), [])
    }))
    microsoft_authenticator = optional(object({
      enabled             = bool
      disabled_reason     = optional(string)
      include_groups      = optional(list(string), ["all_users"])
      exclude_groups      = optional(list(string), [])
      authentication_mode = optional(string, "any")
      show_app_name       = optional(string)
      show_location       = optional(string)
    }))
    sms = optional(object({
      enabled            = bool
      disabled_reason    = optional(string)
      include_groups     = optional(list(string), ["all_users"])
      exclude_groups     = optional(list(string), [])
      usable_for_sign_in = optional(bool, false)
    }))
    software_oath = optional(object({
      enabled         = bool
      disabled_reason = optional(string)
      include_groups  = optional(list(string), ["all_users"])
      exclude_groups  = optional(list(string), [])
    }))
    temporary_access_pass = optional(object({
      enabled                  = bool
      disabled_reason          = optional(string)
      include_groups           = optional(list(string), ["all_users"])
      exclude_groups           = optional(list(string), [])
      default_lifetime_minutes = optional(number)
      minimum_lifetime_minutes = optional(number)
      maximum_lifetime_minutes = optional(number)
      default_length           = optional(number)
      usable_once              = optional(bool)
    }))
    voice = optional(object({
      enabled              = bool
      disabled_reason      = optional(string)
      include_groups       = optional(list(string), ["all_users"])
      exclude_groups       = optional(list(string), [])
      office_phone_allowed = optional(bool)
    }))
    x509_certificate = optional(object({
      enabled         = bool
      disabled_reason = optional(string)
      include_groups  = optional(list(string), ["all_users"])
      exclude_groups  = optional(list(string), [])
    }))
  })
  default = {}

  validation {
    condition     = alltrue([for k, m in var.methods : m == null || try(m.enabled, true) || length(try(trimspace(m.disabled_reason), "")) > 0])
    error_message = "Turning a method off needs a disabled_reason, such as the method replacing it: ${join(", ", sort([for k, m in var.methods : k if m != null && !try(m.enabled, true) && length(try(trimspace(m.disabled_reason), "")) == 0]))}."
  }
}

variable "policy_migration_state" {
  description = <<DESC
Where the tenant is in moving from the legacy MFA and self-service password reset policies to this
policy: preMigration, migrationInProgress or migrationComplete. At migrationComplete the legacy
policies stop applying, so set it once the methods here cover what they allowed. Null leaves it as
it is.
DESC
  type        = string
  default     = null

  validation {
    condition     = var.policy_migration_state == null || contains(["preMigration", "migrationInProgress", "migrationComplete"], coalesce(var.policy_migration_state, "-"))
    error_message = "policy_migration_state must be preMigration, migrationInProgress or migrationComplete."
  }
}

variable "registration_campaign" {
  description = <<DESC
The registration campaign, which prompts users at sign-in to set up a stronger method: state
(default, enabled or disabled), method (microsoftAuthenticator or fido2), snooze_days (0 to 14; 0
prompts at every sign-in) and the groups it includes (all_users or group object ids) and excludes.
At default Microsoft runs the campaign and picks the method, the snooze and who it includes, so only
exclude_groups counts. Null leaves it as it is.
DESC
  type = object({
    state          = string
    method         = optional(string, "microsoftAuthenticator")
    snooze_days    = optional(number, 1)
    include_groups = optional(list(string), ["all_users"])
    exclude_groups = optional(list(string), [])
  })
  default = null

  validation {
    condition     = var.registration_campaign == null || contains(["default", "enabled", "disabled"], try(var.registration_campaign.state, ""))
    error_message = "registration_campaign state must be default, enabled or disabled."
  }

  validation {
    condition     = var.registration_campaign == null || contains(["microsoftauthenticator", "fido2"], lower(try(var.registration_campaign.method, "")))
    error_message = "registration_campaign method must be microsoftAuthenticator or fido2."
  }

  validation {
    condition     = var.registration_campaign == null || (try(var.registration_campaign.snooze_days, 1) >= 0 && try(var.registration_campaign.snooze_days, 1) <= 14 && floor(try(var.registration_campaign.snooze_days, 1)) == try(var.registration_campaign.snooze_days, 1))
    error_message = "registration_campaign snooze_days must be a whole number from 0 to 14."
  }
}

variable "retry_error_message_regex" {
  description = <<DESC
Regular expressions for errors from Graph to retry on, beyond the ones the provider always retries
(408, 429 and 5xx). Null or an empty list retries only those. Each is looked for in the status, the
error code and the message of an answer that failed, such as "does not exist". One that fits a 404
makes a refresh of something deleted outside Terraform wait until the read timeout.
DESC
  type        = list(string)
  default     = null
}

variable "timeouts" {
  description = "Timeouts for each call's create, read, update and delete, as Go durations such as 5m. Unset keys use the provider's defaults."
  type = object({
    create = optional(string)
    delete = optional(string)
    read   = optional(string)
    update = optional(string)
  })
  default = {}
}
