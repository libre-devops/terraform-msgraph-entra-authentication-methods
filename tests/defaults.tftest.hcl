# Plan-time tests with a mocked msgraph provider: no cloud, no credentials. They pin what the module
# sends for each method, that a method left out is not touched, that turning one off needs a reason,
# and that the plan refuses to leave no lasting sign-in method on, counting the tenant's current
# state for the methods not given.

mock_provider "msgraph" {}

# The tenant as read: Authenticator and SMS on, everything else off.
override_data {
  target = data.msgraph_resource.methods_policy
  values = {
    output = {
      configurations = [
        { id = "Email", state = "enabled" },
        { id = "Fido2", state = "disabled" },
        { id = "HardwareOath", state = "disabled" },
        { id = "MicrosoftAuthenticator", state = "enabled" },
        { id = "Sms", state = "enabled" },
        { id = "SoftwareOath", state = "disabled" },
        { id = "TemporaryAccessPass", state = "enabled" },
        { id = "Voice", state = "disabled" },
        { id = "X509Certificate", state = "disabled" },
      ]
    }
  }
}

run "nothing_by_default" {
  command = plan

  assert {
    condition     = length(msgraph_update_resource.email) + length(msgraph_update_resource.fido2) + length(msgraph_update_resource.hardware_oath) + length(msgraph_update_resource.microsoft_authenticator) + length(msgraph_update_resource.sms) + length(msgraph_update_resource.software_oath) + length(msgraph_update_resource.temporary_access_pass) + length(msgraph_update_resource.voice) + length(msgraph_update_resource.x509_certificate) + length(msgraph_update_resource.policy) + length(data.msgraph_resource.methods_policy) == 0
    error_message = "With nothing set, nothing should be read or written."
  }
}

run "passkeys_on_for_everyone" {
  command = plan

  variables {
    methods = {
      fido2 = {
        enabled                   = true
        self_service_registration = true
        key_restrictions          = { enforced = true, enforcement_type = "allow", aaguids = ["cb69481e-8ff7-4039-93ec-0a2729a154a8"] }
      }
    }
  }

  assert {
    condition     = msgraph_update_resource.fido2[0].url == "policies/authenticationMethodsPolicy/authenticationMethodConfigurations/Fido2"
    error_message = "The method should be written to its own configuration."
  }

  assert {
    condition = jsonencode(msgraph_update_resource.fido2[0].body) == jsonencode({
      "@odata.type"                    = "#microsoft.graph.fido2AuthenticationMethodConfiguration"
      state                            = "enabled"
      includeTargets                   = [{ id = "all_users", targetType = "group" }]
      excludeTargets                   = []
      isSelfServiceRegistrationAllowed = true
      keyRestrictions                  = { isEnforced = true, enforcementType = "allow", aaGuids = ["cb69481e-8ff7-4039-93ec-0a2729a154a8"] }
    })
    error_message = "The body should carry the type, state, groups and the passkey settings given."
  }

  assert {
    condition     = length(data.msgraph_resource.methods_policy) == 0
    error_message = "The tenant should not be read when no method is turned off."
  }
}

run "authenticator_targets_carry_the_mode" {
  command = plan

  variables {
    methods = {
      microsoft_authenticator = {
        enabled             = true
        include_groups      = ["11111111-1111-1111-1111-111111111111"]
        exclude_groups      = ["22222222-2222-2222-2222-222222222222"]
        authentication_mode = "push"
        show_app_name       = "enabled"
        show_location       = "enabled"
      }
    }
  }

  assert {
    condition     = msgraph_update_resource.microsoft_authenticator[0].body.includeTargets == [{ id = "11111111-1111-1111-1111-111111111111", targetType = "group", authenticationMode = "push" }]
    error_message = "An Authenticator target should carry the authentication mode."
  }

  assert {
    condition     = msgraph_update_resource.microsoft_authenticator[0].body.excludeTargets == [{ id = "22222222-2222-2222-2222-222222222222", targetType = "group" }]
    error_message = "Excluded groups should be sent."
  }

  assert {
    condition     = msgraph_update_resource.microsoft_authenticator[0].body.featureSettings.displayLocationInformationRequiredState.state == "enabled" && msgraph_update_resource.microsoft_authenticator[0].body.featureSettings.displayAppInformationRequiredState.excludeTarget.id == "00000000-0000-0000-0000-000000000000"
    error_message = "Both display settings should be sent, excluding nobody."
  }
}

run "authenticator_without_display_settings_leaves_them" {
  command = plan

  variables {
    methods = { microsoft_authenticator = { enabled = true } }
  }

  assert {
    condition     = !can(msgraph_update_resource.microsoft_authenticator[0].body.featureSettings)
    error_message = "Display settings not given should not be sent."
  }
}

run "display_settings_go_together" {
  command = plan
  variables {
    methods = { microsoft_authenticator = { enabled = true, show_app_name = "enabled" } }
  }
  expect_failures = [terraform_data.guard]
}

run "sms_targets_carry_sign_in" {
  command = plan

  variables {
    methods = { sms = { enabled = true, usable_for_sign_in = true, include_groups = ["33333333-3333-3333-3333-333333333333"] } }
  }

  assert {
    condition     = msgraph_update_resource.sms[0].body.includeTargets == [{ id = "33333333-3333-3333-3333-333333333333", targetType = "group", isUsableForSignIn = true }]
    error_message = "An SMS target should carry whether it signs in."
  }

  expect_failures = [check.phone_methods_are_visible, check.no_sms_sign_in]
}

run "turning_off_needs_a_reason" {
  command = plan
  variables {
    methods = { sms = { enabled = false } }
  }
  expect_failures = [var.methods]
}

run "turning_off_with_a_reason_is_recorded" {
  command = plan

  variables {
    methods = { sms = { enabled = false, disabled_reason = "Replaced by Authenticator" } }
  }

  assert {
    condition     = msgraph_update_resource.sms[0].body.state == "disabled" && output.disabled_reasons == { Sms = "Replaced by Authenticator" }
    error_message = "SMS should be turned off with its reason recorded."
  }

  assert {
    condition     = length(data.msgraph_resource.methods_policy) == 1 && contains(local.lasting_methods_left_on, "MicrosoftAuthenticator")
    error_message = "The tenant should be read, and Authenticator counted as still on."
  }
}

run "the_last_lasting_method_cannot_go" {
  command = plan

  variables {
    methods = {
      microsoft_authenticator = { enabled = false, disabled_reason = "Testing the guard" }
      sms                     = { enabled = false, disabled_reason = "Testing the guard" }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "email_and_passes_do_not_count" {
  command = plan

  variables {
    methods = {
      microsoft_authenticator = { enabled = false, disabled_reason = "Testing the guard" }
      sms                     = { enabled = false, disabled_reason = "Testing the guard" }
      email                   = { enabled = true }
      temporary_access_pass   = { enabled = true }
    }
  }

  expect_failures = [terraform_data.guard]
}

run "turning_one_off_and_another_on_is_fine" {
  command = plan

  variables {
    methods = {
      microsoft_authenticator = { enabled = false, disabled_reason = "Moving to passkeys" }
      sms                     = { enabled = false, disabled_reason = "Moving to passkeys" }
      fido2                   = { enabled = true }
    }
  }

  assert {
    condition     = local.lasting_methods_left_on == ["Fido2"]
    error_message = "Passkeys should be the method left on."
  }
}

run "temporary_access_pass_settings" {
  command = plan

  variables {
    methods = {
      temporary_access_pass = { enabled = true, default_lifetime_minutes = 60, minimum_lifetime_minutes = 60, maximum_lifetime_minutes = 480, default_length = 8, usable_once = true }
    }
  }

  assert {
    condition     = msgraph_update_resource.temporary_access_pass[0].body.maximumLifetimeInMinutes == 480 && msgraph_update_resource.temporary_access_pass[0].body.isUsableOnce == true
    error_message = "The pass settings should be sent."
  }
}

run "temporary_access_pass_problems_are_named" {
  command = plan

  variables {
    methods = {
      temporary_access_pass = { enabled = true, default_lifetime_minutes = 5, minimum_lifetime_minutes = 600, maximum_lifetime_minutes = 60, default_length = 64 }
    }
  }

  assert {
    condition     = length(local.setting_problems) == 4
    error_message = "Expected four problems (default too short, length too long, minimum above maximum, default outside the range); got: ${join(" | ", local.setting_problems)}"
  }

  expect_failures = [terraform_data.guard]
}

run "an_empty_allow_list_would_block_every_passkey" {
  command = plan
  variables {
    methods = { fido2 = { enabled = true, key_restrictions = { enforced = true, enforcement_type = "allow", aaguids = [] } } }
  }
  expect_failures = [terraform_data.guard]
}

run "group_problems_are_named" {
  command = plan

  variables {
    methods = {
      software_oath = { enabled = true, include_groups = ["all_users", "44444444-4444-4444-4444-444444444444"], exclude_groups = ["all_users"] }
      voice         = { enabled = true, include_groups = [] }
    }
  }

  assert {
    condition     = length(local.group_problems) == 3
    error_message = "Expected three problems; got: ${join(" | ", local.group_problems)}"
  }

  expect_failures = [terraform_data.guard, check.phone_methods_are_visible]
}

run "registration_campaign_and_migration" {
  command = plan

  variables {
    registration_campaign  = { state = "enabled", snooze_days = 3, exclude_groups = ["55555555-5555-5555-5555-555555555555"] }
    policy_migration_state = "migrationComplete"
  }

  assert {
    condition = msgraph_update_resource.policy[0].body == {
      policyMigrationState = "migrationComplete"
      registrationEnforcement = {
        authenticationMethodsRegistrationCampaign = {
          state                = "enabled"
          snoozeDurationInDays = 3
          includeTargets       = [{ id = "all_users", targetType = "group", targetedAuthenticationMethod = "microsoftAuthenticator" }]
          excludeTargets       = [{ id = "55555555-5555-5555-5555-555555555555", targetType = "group" }]
        }
      }
    }
    error_message = "The campaign and migration state should be sent in Graph's shape."
  }
}

run "every_method_goes_to_its_own_configuration" {
  command = plan

  variables {
    methods = {
      email                   = { enabled = true }
      fido2                   = { enabled = true }
      hardware_oath           = { enabled = true }
      microsoft_authenticator = { enabled = true }
      sms                     = { enabled = true }
      software_oath           = { enabled = true }
      temporary_access_pass   = { enabled = true }
      voice                   = { enabled = true }
      x509_certificate        = { enabled = true }
    }
  }

  assert {
    condition = { for r in concat(
      msgraph_update_resource.email, msgraph_update_resource.fido2, msgraph_update_resource.hardware_oath,
      msgraph_update_resource.microsoft_authenticator, msgraph_update_resource.sms, msgraph_update_resource.software_oath,
      msgraph_update_resource.temporary_access_pass, msgraph_update_resource.voice, msgraph_update_resource.x509_certificate,
      ) : basename(r.url) => r.body["@odata.type"] } == {
      Email                  = "#microsoft.graph.emailAuthenticationMethodConfiguration"
      Fido2                  = "#microsoft.graph.fido2AuthenticationMethodConfiguration"
      HardwareOath           = "#microsoft.graph.hardwareOathAuthenticationMethodConfiguration"
      MicrosoftAuthenticator = "#microsoft.graph.microsoftAuthenticatorAuthenticationMethodConfiguration"
      Sms                    = "#microsoft.graph.smsAuthenticationMethodConfiguration"
      SoftwareOath           = "#microsoft.graph.softwareOathAuthenticationMethodConfiguration"
      TemporaryAccessPass    = "#microsoft.graph.temporaryAccessPassAuthenticationMethodConfiguration"
      Voice                  = "#microsoft.graph.voiceAuthenticationMethodConfiguration"
      X509Certificate        = "#microsoft.graph.x509CertificateAuthenticationMethodConfiguration"
    }
    error_message = "Each method should be written once, to its own configuration, with its own type."
  }

  expect_failures = [check.phone_methods_are_visible]
}

run "a_campaign_microsoft_runs_is_left_to_it" {
  command = plan

  variables {
    registration_campaign = { state = "default", exclude_groups = ["55555555-5555-5555-5555-555555555555"] }
  }

  assert {
    condition     = msgraph_update_resource.policy[0].body.registrationEnforcement.authenticationMethodsRegistrationCampaign == { state = "default", excludeTargets = [{ id = "55555555-5555-5555-5555-555555555555", targetType = "group" }] }
    error_message = "At default Microsoft picks the method and the snooze, so sending them would show as a change on every plan."
  }
}

run "a_passkey_campaign_uses_the_name_graph_returns" {
  command = plan

  variables {
    registration_campaign = { state = "enabled", method = "fido2" }
  }

  assert {
    condition     = msgraph_update_resource.policy[0].body.registrationEnforcement.authenticationMethodsRegistrationCampaign.includeTargets[0].targetedAuthenticationMethod == "FIDO2"
    error_message = "The passkey method should be sent as Graph returns it."
  }
}

run "campaign_snooze_is_bounded" {
  command = plan
  variables {
    registration_campaign = { state = "enabled", snooze_days = 30 }
  }
  expect_failures = [var.registration_campaign]
}

run "bad_migration_state_fails" {
  command = plan
  variables {
    policy_migration_state = "complete"
  }
  expect_failures = [var.policy_migration_state]
}
