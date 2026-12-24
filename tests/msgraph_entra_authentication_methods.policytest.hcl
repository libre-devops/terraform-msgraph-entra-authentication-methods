policytest {
  targets = ["msgraph_entra_authentication_methods.policy.hcl"]
}

locals {
  sms           = "policies/authenticationMethodsPolicy/authenticationMethodConfigurations/Sms"
  voice         = "policies/authenticationMethodsPolicy/authenticationMethodConfigurations/Voice"
  authenticator = "policies/authenticationMethodsPolicy/authenticationMethodConfigurations/MicrosoftAuthenticator"
  access_pass   = "policies/authenticationMethodsPolicy/authenticationMethodConfigurations/TemporaryAccessPass"
}

# What the module builds for SMS when it is turned off and nothing else is given.
resource "msgraph_update_resource" "sms_off" {
  attrs = {
    url = local.sms
    body = {
      "@odata.type"  = "#microsoft.graph.smsAuthenticationMethodConfiguration"
      state          = "disabled"
      includeTargets = [{ id = "all_users", targetType = "group", isUsableForSignIn = false }]
      excludeTargets = []
    }
  }
}

resource "msgraph_update_resource" "sms_on" {
  expect_failure = true
  attrs = {
    url = local.sms
    body = {
      state          = "enabled"
      includeTargets = [{ id = "all_users", targetType = "group", isUsableForSignIn = false }]
    }
  }
}

resource "msgraph_update_resource" "voice_on" {
  expect_failure = true
  attrs = {
    url = local.voice
    body = {
      state          = "enabled"
      includeTargets = [{ id = "all_users", targetType = "group" }]
    }
  }
}

# The state is not written here, so it stays as the tenant has it.
resource "msgraph_update_resource" "voice_without_a_state" {
  attrs = {
    url  = local.voice
    body = { isOfficePhoneAllowed = false }
  }
}

# The state is left out here and in the next one, so that only the targets are judged.
resource "msgraph_update_resource" "sms_as_the_whole_sign_in" {
  expect_failure = true
  attrs = {
    url = local.sms
    body = {
      includeTargets = [
        { id = "all_users", targetType = "group", isUsableForSignIn = false },
        { id = "00000000-0000-0000-0000-000000000000", targetType = "group", isUsableForSignIn = true },
      ]
    }
  }
}

resource "msgraph_update_resource" "sms_sign_in_left_out" {
  expect_failure = true
  attrs = {
    url  = local.sms
    body = { includeTargets = [{ id = "all_users", targetType = "group" }] }
  }
}

resource "msgraph_update_resource" "sms_only_as_a_second_step" {
  attrs = {
    url  = local.sms
    body = { includeTargets = [{ id = "all_users", targetType = "group", isUsableForSignIn = false }] }
  }
}

# Nobody can sign in with a method that is off.
resource "msgraph_update_resource" "sms_off_with_sign_in_left_on" {
  attrs = {
    url = local.sms
    body = {
      state          = "disabled"
      includeTargets = [{ id = "all_users", targetType = "group", isUsableForSignIn = true }]
    }
  }
}

resource "msgraph_update_resource" "sms_targets_null" {
  attrs = {
    url  = local.sms
    body = { state = "disabled", includeTargets = null }
  }
}

# Graph takes the address in any case, with a slash in front or not, and so does the policy.
resource "msgraph_update_resource" "sms_in_lower_case" {
  expect_failure = true
  attrs = {
    url  = "/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/sms"
    body = { state = "enabled" }
  }
}

# What the module builds for Microsoft Authenticator when only the required inputs are given.
resource "msgraph_update_resource" "module_defaults" {
  attrs = {
    url = local.authenticator
    body = {
      "@odata.type"  = "#microsoft.graph.microsoftAuthenticatorAuthenticationMethodConfiguration"
      state          = "enabled"
      includeTargets = [{ id = "all_users", targetType = "group", authenticationMode = "any" }]
      excludeTargets = []
    }
  }
}

resource "msgraph_update_resource" "authenticator_shows_app_and_location" {
  attrs = {
    url = local.authenticator
    body = {
      state = "enabled"
      featureSettings = {
        displayAppInformationRequiredState      = { state = "enabled" }
        displayLocationInformationRequiredState = { state = "enabled" }
      }
    }
  }
}

resource "msgraph_update_resource" "authenticator_hides_the_app" {
  expect_failure = true
  attrs = {
    url = local.authenticator
    body = {
      state = "enabled"
      featureSettings = {
        displayAppInformationRequiredState      = { state = "disabled" }
        displayLocationInformationRequiredState = { state = "enabled" }
      }
    }
  }
}

# Microsoft shows neither when the choice is left to it.
resource "msgraph_update_resource" "authenticator_leaves_location_to_microsoft" {
  expect_failure = true
  attrs = {
    url = local.authenticator
    body = {
      state = "enabled"
      featureSettings = {
        displayAppInformationRequiredState      = { state = "enabled" }
        displayLocationInformationRequiredState = { state = "default" }
      }
    }
  }
}

resource "msgraph_update_resource" "access_pass_used_once" {
  attrs = {
    url  = local.access_pass
    body = { state = "enabled", isUsableOnce = true }
  }
}

resource "msgraph_update_resource" "access_pass_used_many_times" {
  expect_failure = true
  attrs = {
    url  = local.access_pass
    body = { state = "enabled", isUsableOnce = false }
  }
}

# Whether a pass is used once is not written here, so it stays as the tenant has it.
resource "msgraph_update_resource" "access_pass_without_the_setting" {
  attrs = {
    url  = local.access_pass
    body = { state = "enabled" }
  }
}

# Other methods and other Graph resources are left alone.
resource "msgraph_update_resource" "email" {
  attrs = {
    url  = "policies/authenticationMethodsPolicy/authenticationMethodConfigurations/Email"
    body = { state = "enabled", includeTargets = [{ id = "all_users", targetType = "group" }] }
  }
}

resource "msgraph_update_resource" "something_else" {
  attrs = {
    url = "policies/authorizationPolicy"
    body = {
      state           = "enabled"
      isUsableOnce    = false
      featureSettings = {}
    }
  }
}
