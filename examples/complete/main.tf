module "authentication_methods" {
  source = "../.."

  # Stronger methods on, nothing turned off: switching off a method in a shared test tenant can
  # lock its test users out. The module README shows turning SMS and voice off.
  methods = {
    email = { enabled = true }

    fido2 = {
      enabled                   = true
      self_service_registration = true
    }

    microsoft_authenticator = {
      enabled             = true
      authentication_mode = "any"
      show_app_name       = "enabled"
      show_location       = "enabled"
    }

    software_oath = { enabled = true }

    # One-time passes for onboarding and recovery, an hour by default and never more than eight.
    temporary_access_pass = {
      enabled                  = true
      default_lifetime_minutes = 60
      minimum_lifetime_minutes = 60
      maximum_lifetime_minutes = 480
      default_length           = 8
      usable_once              = true
    }
  }

  # Microsoft manages the registration campaign while its state is default.
  registration_campaign = {
    state = "default"
  }

  retry_error_message_regex = ["TooManyRequests"]
}
