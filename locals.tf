locals {
  guid_pattern = "^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$"

  configurations_url = "policies/authenticationMethodsPolicy/authenticationMethodConfigurations"

  method_ids = {
    email                   = "Email"
    fido2                   = "Fido2"
    hardware_oath           = "HardwareOath"
    microsoft_authenticator = "MicrosoftAuthenticator"
    sms                     = "Sms"
    software_oath           = "SoftwareOath"
    temporary_access_pass   = "TemporaryAccessPass"
    voice                   = "Voice"
    x509_certificate        = "X509Certificate"
  }

  method_types = {
    email                   = "#microsoft.graph.emailAuthenticationMethodConfiguration"
    fido2                   = "#microsoft.graph.fido2AuthenticationMethodConfiguration"
    hardware_oath           = "#microsoft.graph.hardwareOathAuthenticationMethodConfiguration"
    microsoft_authenticator = "#microsoft.graph.microsoftAuthenticatorAuthenticationMethodConfiguration"
    sms                     = "#microsoft.graph.smsAuthenticationMethodConfiguration"
    software_oath           = "#microsoft.graph.softwareOathAuthenticationMethodConfiguration"
    temporary_access_pass   = "#microsoft.graph.temporaryAccessPassAuthenticationMethodConfiguration"
    voice                   = "#microsoft.graph.voiceAuthenticationMethodConfiguration"
    x509_certificate        = "#microsoft.graph.x509CertificateAuthenticationMethodConfiguration"
  }

  # The methods a member can keep signing in with. Email codes (self-service password reset and
  # guests only) and Temporary Access Passes (which expire) do not count.
  lasting_methods = ["Fido2", "HardwareOath", "MicrosoftAuthenticator", "Sms", "SoftwareOath", "Voice", "X509Certificate"]

  # A feature setting excludes nobody with the all-zero group id, as the admin center writes it.
  no_one = "00000000-0000-0000-0000-000000000000"

  given = { for k, m in var.methods : k => m if m != null }

  # ---------------------------------------------------------------------------------------------
  # Problems a variable validation cannot see on its own, each naming where it was given.
  # ---------------------------------------------------------------------------------------------
  group_sets = merge(
    { for k, m in local.given : "methods.${k}" => { include = m.include_groups, exclude = m.exclude_groups } },
    var.registration_campaign == null ? {} : { "registration_campaign" = { include = var.registration_campaign.include_groups, exclude = var.registration_campaign.exclude_groups } },
  )

  group_problems = flatten([
    for where, g in local.group_sets : concat(
      length(g.include) == 0 ? ["${where}: include_groups is empty; use all_users for everyone."] : [],
      contains(g.include, "all_users") && length(g.include) > 1 ? ["${where}: all_users stands alone in include_groups."] : [],
      [for id in g.include : "${where}: include group ${id} is not all_users or a group object id." if id != "all_users" && !can(regex(local.guid_pattern, id))],
      [for id in g.exclude : "${where}: exclude group ${id} is not a group object id." if !can(regex(local.guid_pattern, id))],
    )
  ])

  feature_states = ["default", "enabled", "disabled"]
  tap            = try(local.given.temporary_access_pass, null)

  setting_problems = concat(
    try(local.given.email.external_users_can_use_email_otp, null) == null || contains(local.feature_states, try(local.given.email.external_users_can_use_email_otp, "")) ? [] : ["methods.email: external_users_can_use_email_otp must be default, enabled or disabled."],
    try(local.given.fido2.key_restrictions, null) == null ? [] : concat(
      contains(["allow", "block"], local.given.fido2.key_restrictions.enforcement_type) ? [] : ["methods.fido2: key_restrictions enforcement_type must be allow or block."],
      [for a in local.given.fido2.key_restrictions.aaguids : "methods.fido2: key_restrictions AAGUID ${a} is not a GUID." if !can(regex(local.guid_pattern, a))],
      local.given.fido2.key_restrictions.enforced && local.given.fido2.key_restrictions.enforcement_type == "allow" && length(local.given.fido2.key_restrictions.aaguids) == 0 ? ["methods.fido2: key_restrictions allows no key models, which would block every passkey; name the AAGUIDs to allow."] : [],
    ),
    try(local.given.microsoft_authenticator, null) == null ? [] : concat(
      contains(["any", "push", "deviceBasedPush"], local.given.microsoft_authenticator.authentication_mode) ? [] : ["methods.microsoft_authenticator: authentication_mode must be any, push or deviceBasedPush."],
      [for f in ["show_app_name", "show_location"] : "methods.microsoft_authenticator: ${f} must be default, enabled or disabled." if local.given.microsoft_authenticator[f] != null && !contains(local.feature_states, coalesce(local.given.microsoft_authenticator[f], "-"))],
      (local.given.microsoft_authenticator.show_app_name == null) != (local.given.microsoft_authenticator.show_location == null) ? ["methods.microsoft_authenticator: give show_app_name and show_location together; Graph keeps them as one setting."] : [],
    ),
    local.tap == null ? [] : concat(
      [
        for f in ["default_lifetime_minutes", "minimum_lifetime_minutes", "maximum_lifetime_minutes"] : "methods.temporary_access_pass: ${f} must be a whole number from 10 to 43200 (30 days)."
        if local.tap[f] != null && !(try(local.tap[f] >= 10 && local.tap[f] <= 43200 && floor(local.tap[f]) == local.tap[f], false))
      ],
      local.tap.default_length != null && !(try(local.tap.default_length >= 8 && local.tap.default_length <= 48 && floor(local.tap.default_length) == local.tap.default_length, false)) ? ["methods.temporary_access_pass: default_length must be a whole number from 8 to 48."] : [],
      try(local.tap.minimum_lifetime_minutes > local.tap.maximum_lifetime_minutes, false) ? ["methods.temporary_access_pass: minimum_lifetime_minutes is more than maximum_lifetime_minutes."] : [],
      try(local.tap.default_lifetime_minutes < local.tap.minimum_lifetime_minutes, false) || try(local.tap.default_lifetime_minutes > local.tap.maximum_lifetime_minutes, false) ? ["methods.temporary_access_pass: default_lifetime_minutes must lie between the minimum and maximum."] : [],
    ),
  )

  violations = concat(local.group_problems, local.setting_problems)

  # ---------------------------------------------------------------------------------------------
  # Never leave no lasting method on. The tenant's current states are read only when a method is
  # being turned off; a method not given keeps its current state.
  # ---------------------------------------------------------------------------------------------
  any_disabled   = anytrue([for k, m in local.given : !m.enabled])
  given_enabled  = { for k, m in local.given : local.method_ids[k] => m.enabled }
  current_states = { for c in try(data.msgraph_resource.methods_policy[0].output.configurations, []) : c.id => c.state }
  lasting_methods_left_on = [
    for id in local.lasting_methods : id
    if(contains(keys(local.given_enabled), id) ? local.given_enabled[id] : lookup(local.current_states, id, "disabled") == "enabled")
  ]

  # ---------------------------------------------------------------------------------------------
  # Bodies, in Graph's names. A setting left out is not sent.
  # ---------------------------------------------------------------------------------------------
  include_targets = {
    for k, m in local.given : k => [
      for g in m.include_groups : {
        for kk, vv in {
          id                 = g
          targetType         = "group"
          authenticationMode = k == "microsoft_authenticator" ? try(m.authentication_mode, "any") : null
          isUsableForSignIn  = k == "sms" ? try(m.usable_for_sign_in, false) : null
        } : kk => vv if vv != null
      }
    ]
  }

  method_settings = {
    email = {
      allowExternalIdToUseEmailOtp = try(local.given.email.external_users_can_use_email_otp, null)
    }
    fido2 = {
      isSelfServiceRegistrationAllowed = try(local.given.fido2.self_service_registration, null)
      keyRestrictions = try({
        isEnforced      = local.given.fido2.key_restrictions.enforced
        enforcementType = local.given.fido2.key_restrictions.enforcement_type
        aaGuids         = local.given.fido2.key_restrictions.aaguids
      }, null)
    }
    microsoft_authenticator = {
      featureSettings = try(local.given.microsoft_authenticator.show_app_name, null) == null ? null : try({
        displayAppInformationRequiredState = {
          state         = local.given.microsoft_authenticator.show_app_name
          includeTarget = { targetType = "group", id = "all_users" }
          excludeTarget = { targetType = "group", id = local.no_one }
        }
        displayLocationInformationRequiredState = {
          state         = local.given.microsoft_authenticator.show_location
          includeTarget = { targetType = "group", id = "all_users" }
          excludeTarget = { targetType = "group", id = local.no_one }
        }
      }, null)
    }
    temporary_access_pass = {
      defaultLifetimeInMinutes = try(local.tap.default_lifetime_minutes, null)
      minimumLifetimeInMinutes = try(local.tap.minimum_lifetime_minutes, null)
      maximumLifetimeInMinutes = try(local.tap.maximum_lifetime_minutes, null)
      defaultLength            = try(local.tap.default_length, null)
      isUsableOnce             = try(local.tap.usable_once, null)
    }
    voice = {
      isOfficePhoneAllowed = try(local.given.voice.office_phone_allowed, null)
    }
  }

  method_bodies = {
    for k, m in local.given : local.method_ids[k] => {
      for kk, vv in merge(
        {
          "@odata.type"  = local.method_types[k]
          state          = m.enabled ? "enabled" : "disabled"
          includeTargets = local.include_targets[k]
          excludeTargets = [for g in m.exclude_groups : { id = g, targetType = "group" }]
        },
        try(local.method_settings[k], {}),
      ) : kk => vv if vv != null
    }
  }

  campaign_is_ours = try(var.registration_campaign.state, "default") != "default"

  # As Graph returns them: it takes any case, and a different one would show as a change.
  campaign_methods = { microsoftauthenticator = "microsoftAuthenticator", fido2 = "FIDO2" }

  policy_body = {
    for k, v in {
      policyMigrationState = var.policy_migration_state
      # At default Microsoft runs the campaign: it picks the method, to suit the methods that are on,
      # and the snooze, whatever is sent. So only the state and who is left out are sent then.
      registrationEnforcement = var.registration_campaign == null ? null : {
        authenticationMethodsRegistrationCampaign = {
          for kk, vv in {
            state                = var.registration_campaign.state
            snoozeDurationInDays = local.campaign_is_ours ? var.registration_campaign.snooze_days : null
            includeTargets       = local.campaign_is_ours ? [for g in var.registration_campaign.include_groups : { id = g, targetType = "group", targetedAuthenticationMethod = local.campaign_methods[lower(var.registration_campaign.method)] }] : null
            excludeTargets       = [for g in var.registration_campaign.exclude_groups : { id = g, targetType = "group" }]
          } : kk => vv if vv != null
        }
      }
    } : k => v if v != null
  }
}

# The provider looks for these in every answer from Graph. An expression that also fits one that worked
# would send the call again, so each has to come after a status of 400 or more. One that names the
# RESPONSE itself is used as it is.
locals {
  retry_expressions = [
    for expression in coalesce(var.retry_error_message_regex, []) :
    strcontains(expression, "RESPONSE") ? expression : "(?s)RESPONSE [45][0-9]{2}: .*(?:${expression})"
  ]
  retry = length(local.retry_expressions) == 0 ? null : { error_message_regex = local.retry_expressions }
}
