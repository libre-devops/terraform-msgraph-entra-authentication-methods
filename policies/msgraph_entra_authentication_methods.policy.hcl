# Which sign-in methods a tenant should allow, and how. In an HCP Terraform or Terraform Enterprise policy set they
# check every authentication method configuration written with msgraph_update_resource, whichever module or resource
# block it comes from. Settings a plan does not write are not checked.
policy {
  required_providers {
    msgraph = {
      source  = "Microsoft/msgraph"
      version = ">= 0.6.0, < 1.0.0"
    }
  }
}

resource_policy "msgraph_update_resource" "auth_method_sms_and_voice_off" {
  enforcement_level = "advisory"

  locals {
    # Graph takes the address in any case, with a slash in front or not.
    url = core::lower(core::trimprefix(attrs.url, "/"))
  }

  filter = core::try(attrs.body.state, null) != null && (
    local.url == "policies/authenticationmethodspolicy/authenticationmethodconfigurations/sms" ||
    local.url == "policies/authenticationmethodspolicy/authenticationmethodconfigurations/voice"
  )

  enforce {
    condition     = attrs.body.state == "disabled"
    error_message = "Set state to disabled for SMS and voice (enabled = false in the Libre DevOps module), because phone numbers can be ported or intercepted. Ignore this while some people cannot use Microsoft Authenticator or passkeys yet."
  }
}

resource_policy "msgraph_update_resource" "auth_method_sms_is_not_the_whole_sign_in" {
  enforcement_level = "advisory"

  locals {
    url = core::lower(core::trimprefix(attrs.url, "/"))
  }

  # While SMS is off, nobody can sign in with it whatever the targets say.
  filter = local.url == "policies/authenticationmethodspolicy/authenticationmethodconfigurations/sms" && core::try(attrs.body.state, null) != "disabled" && core::try(core::length(attrs.body.includeTargets), 0) > 0

  enforce {
    condition = core::alltrue([
      for target in attrs.body.includeTargets : core::try(target.isUsableForSignIn, null) == false
    ])
    error_message = "Set isUsableForSignIn to false in every includeTargets entry (usable_for_sign_in in the Libre DevOps module), so that a phone number alone is not enough to sign in. Ignore this for a group of frontline workers who need it."
  }
}

resource_policy "msgraph_update_resource" "auth_method_authenticator_shows_context" {
  enforcement_level = "advisory"

  filter = core::lower(core::trimprefix(attrs.url, "/")) == "policies/authenticationmethodspolicy/authenticationmethodconfigurations/microsoftauthenticator" && core::try(attrs.body.featureSettings != null, false)

  locals {
    shows_app      = core::try(attrs.body.featureSettings.displayAppInformationRequiredState.state, null) == "enabled"
    shows_location = core::try(attrs.body.featureSettings.displayLocationInformationRequiredState.state, null) == "enabled"
  }

  enforce {
    condition     = core::alltrue([local.shows_app, local.shows_location])
    error_message = "Set state to enabled in displayAppInformationRequiredState and displayLocationInformationRequiredState (show_app_name and show_location in the Libre DevOps module), so that people can see which app and place a sign-in request comes from before they approve it."
  }
}

resource_policy "msgraph_update_resource" "auth_method_temporary_access_pass_used_once" {
  enforcement_level = "advisory"

  filter = core::lower(core::trimprefix(attrs.url, "/")) == "policies/authenticationmethodspolicy/authenticationmethodconfigurations/temporaryaccesspass" && core::try(attrs.body.isUsableOnce, null) != null

  enforce {
    condition     = attrs.body.isUsableOnce == true
    error_message = "Set isUsableOnce to true, so that a Temporary Access Pass that leaks after its first use is worth nothing. Ignore this if people need one pass for several sign-ins, such as setting up a new computer."
  }
}
