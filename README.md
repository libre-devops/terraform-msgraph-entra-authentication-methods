<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform MSGraph Entra Authentication Methods

Microsoft Entra **authentication methods as code**: which methods are on and for whom (passkeys,
Microsoft Authenticator, OATH tokens, SMS, voice, email codes, Temporary Access Passes and
certificates), their own settings, the registration campaign and the move off the legacy MFA and
password reset policies, set through Microsoft Graph with the
[Microsoft/msgraph](https://registry.terraform.io/providers/Microsoft/msgraph/latest) provider.

[![CI](https://github.com/libre-devops/terraform-msgraph-entra-authentication-methods/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-msgraph-entra-authentication-methods/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-msgraph-entra-authentication-methods?sort=semver&label=release)](https://github.com/libre-devops/terraform-msgraph-entra-authentication-methods/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-msgraph-entra-authentication-methods)](./LICENSE)

---

The `azuread` provider does not reach the authentication methods policy. A mistake here can stop
people signing in, so the module refuses the changes that would.

## Usage

```hcl
module "authentication_methods" {
  source  = "libre-devops/entra-authentication-methods/msgraph"
  version = "~> 1.0"

  methods = {
    fido2                   = { enabled = true, self_service_registration = true }
    microsoft_authenticator = { enabled = true, show_app_name = "enabled", show_location = "enabled" }

    sms   = { enabled = false, disabled_reason = "Replaced by Authenticator and passkeys" }
    voice = { enabled = false, disabled_reason = "Replaced by Authenticator and passkeys" }
  }

  registration_campaign = {
    state          = "enabled"
    method         = "microsoftAuthenticator"
    snooze_days    = 3
    exclude_groups = ["00000000-0000-0000-0000-000000000000"] # break-glass accounts
  }

  policy_migration_state = "migrationComplete"
}
```

| Input | Admin center (Protection, Authentication methods) | Graph |
| ----- | ------------------------------------------------- | ----- |
| `methods.<method>` | Policies: a method's Enable and Target, and its Configure tab | `PATCH .../authenticationMethodConfigurations/<Method>` |
| `registration_campaign` | Registration campaign | `PATCH policies/authenticationMethodsPolicy` |
| `policy_migration_state` | Manage migration | `PATCH policies/authenticationMethodsPolicy` |

Methods are `email`, `fido2` (passkeys), `hardware_oath`, `microsoft_authenticator`, `sms`,
`software_oath`, `temporary_access_pass`, `voice` and `x509_certificate`. Each takes `enabled`,
`include_groups` (`all_users` by default) and `exclude_groups`, and some take settings of their own:
see the `methods` input below.

## Left out means left alone

A method left out is left as it is in the tenant, so the module can take over one method at a time.
A method given has its state and groups written; a setting of its own left out is not sent and keeps
its value. The registration campaign and the migration state are left alone when null.

## What the plan refuses

- turning a method off without a `disabled_reason`, which the outputs repeat
- leaving no lasting sign-in method on. When a method is turned off, the module reads the tenant and
  counts Microsoft Authenticator, passkeys, software and hardware OATH tokens, SMS, voice and
  certificates, taking the tenant's current state for the methods not given. Email codes and
  Temporary Access Passes do not count: email codes serve password reset and guests, and passes
  expire
- a passkey allow list naming no key models, which would block every passkey
- Authenticator's `show_app_name` without `show_location`, or the other way round: Graph keeps them
  as one setting, so giving one alone could reset the other
- Temporary Access Pass lifetimes outside 10 minutes to 30 days, a minimum above the maximum, a
  default outside them, and a length outside 8 to 48
- groups that are not `all_users` or object ids, `all_users` beside other groups, and empty includes
- a registration campaign snooze outside 0 to 14 days, and an unknown state, method or migration state

It warns, without failing, when SMS or voice is on (Microsoft advises Authenticator or passkeys) and
when SMS can be the whole sign-in.

## Before you use it

- **Destroy leaves the methods.** The methods belong to the tenant's one policy, so destroying the
  stack, or removing a method from `methods`, leaves it as last written.
- **Keep break-glass accounts signing in.** Exclude them from a registration campaign, and make sure
  the method they use (usually passkeys) stays on for them.
- **Passkey profiles.** In a tenant moved to passkey profiles, set key restrictions in the profiles,
  which this module leaves alone.
- **Migration.** At `migrationComplete` the legacy MFA and self-service password reset policies stop
  applying. Set it once the methods here cover what they allowed.
- **At `default`, Microsoft runs the registration campaign.** It picks the method to suit what is on
  (turning on passkeys moves it from Authenticator to passkeys) and ignores the snooze, so the module
  sends only the state and `exclude_groups`.
- **Permissions:** Microsoft Graph's `Policy.ReadWrite.AuthenticationMethod`. Signed in as a person,
  the Authentication Policy Administrator role is enough.
- **Changes in the admin center are overwritten.** The next plan shows a change made by hand to a
  method the module manages, and the apply undoes it.

## How Graph behaves

Found on a live tenant in December 2026. The module works round both.

| What Graph does | What you see | What the module does |
| --------------- | ------------ | -------------------- |
| Loses changes to different methods that arrive together | Every change answers 204, and two to four of five are lost | Changes one method at a time: each method is its own resource and waits for the one before |
| Returns the passkey campaign method as `FIDO2`, whatever case is sent | A change on every plan | Sends `FIDO2` |

## Examples

- [`examples/minimal`](./examples/minimal) - Microsoft Authenticator on for everyone, a new
  tenant's own setting, so applying it changes nothing.
- [`examples/complete`](./examples/complete) - passkeys, Authenticator with its display settings,
  one-time Temporary Access Passes and the registration campaign, with nothing turned off.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `auth_method_sms_and_voice_off` | `msgraph_update_resource` | Set state to disabled for SMS and voice (enabled = false in the Libre DevOps module), because phone numbers can be ported or intercepted. Ignore this while some people cannot use Microsoft Authenticator or passkeys yet. |
| `auth_method_sms_is_not_the_whole_sign_in` | `msgraph_update_resource` | Set `isUsableForSignIn` to false in every `includeTargets` entry (`usable_for_sign_in` in the Libre DevOps module), so that a phone number alone is not enough to sign in. Ignore this for a group of frontline workers who need it. |
| `auth_method_authenticator_shows_context` | `msgraph_update_resource` | Set state to enabled in `displayAppInformationRequiredState` and `displayLocationInformationRequiredState` (`show_app_name` and `show_location` in the Libre DevOps module), so that people can see which app and place a sign-in request comes from before they approve it. |
| `auth_method_temporary_access_pass_used_once` | `msgraph_update_resource` | Set `isUsableOnce` to true, so that a Temporary Access Pass that leaks after its first use is worth nothing. Ignore this if people need one pass for several sign-ins, such as setting up a new computer. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform policies and
their tests; needs tfpolicy), and `just docs`. Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Both the file and this table are reviewed
in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0, < 2.0.0 |
| <a name="requirement_msgraph"></a> [msgraph](#requirement\_msgraph) | >= 0.6.0, < 1.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_msgraph"></a> [msgraph](#provider\_msgraph) | >= 0.6.0, < 1.0.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [msgraph_update_resource.email](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.fido2](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.hardware_oath](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.microsoft_authenticator](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.policy](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.sms](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.software_oath](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.temporary_access_pass](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.voice](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [msgraph_update_resource.x509_certificate](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/resources/update_resource) | resource |
| [terraform_data.guard](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [msgraph_resource.methods_policy](https://registry.terraform.io/providers/Microsoft/msgraph/latest/docs/data-sources/resource) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_api_version"></a> [api\_version](#input\_api\_version) | Microsoft Graph API version for every call. The authentication methods policy and every method this module manages are in v1.0. | `string` | `"v1.0"` | no |
| <a name="input_methods"></a> [methods](#input\_methods) | Authentication methods to configure, each optional; a method left out is left as it is in the<br/>tenant. Every method takes:<br/><br/>- enabled: whether users can register and use it. Turning one off is a recorded decision, so it<br/>  needs disabled\_reason, which the outputs repeat.<br/>- include\_groups: who it is for, all\_users (the default) or group object ids.<br/>- exclude\_groups: group object ids it is not for.<br/><br/>and some take settings of their own:<br/><br/>- email: external\_users\_can\_use\_email\_otp (default, enabled or disabled).<br/>- fido2 (passkeys): self\_service\_registration, and key\_restrictions to allow or block key models by<br/>  AAGUID. In a tenant moved to passkey profiles, set restrictions in the profiles instead.<br/>- microsoft\_authenticator: authentication\_mode (any, push or deviceBasedPush, which is passwordless<br/>  only), and show\_app\_name and show\_location (default, enabled or disabled), given together.<br/>- sms: usable\_for\_sign\_in, which lets a phone number be the whole sign-in.<br/>- temporary\_access\_pass: default\_lifetime\_minutes, minimum\_lifetime\_minutes and<br/>  maximum\_lifetime\_minutes (10 to 43200), default\_length (8 to 48) and usable\_once.<br/>- voice: office\_phone\_allowed.<br/><br/>Each method given is written whole: a setting of its own left out is not sent, so it keeps its<br/>value, but the groups are always written. | <pre>object({<br/>    email = optional(object({<br/>      enabled                          = bool<br/>      disabled_reason                  = optional(string)<br/>      include_groups                   = optional(list(string), ["all_users"])<br/>      exclude_groups                   = optional(list(string), [])<br/>      external_users_can_use_email_otp = optional(string)<br/>    }))<br/>    fido2 = optional(object({<br/>      enabled                   = bool<br/>      disabled_reason           = optional(string)<br/>      include_groups            = optional(list(string), ["all_users"])<br/>      exclude_groups            = optional(list(string), [])<br/>      self_service_registration = optional(bool)<br/>      key_restrictions = optional(object({<br/>        enforced         = bool<br/>        enforcement_type = string<br/>        aaguids          = list(string)<br/>      }))<br/>    }))<br/>    hardware_oath = optional(object({<br/>      enabled         = bool<br/>      disabled_reason = optional(string)<br/>      include_groups  = optional(list(string), ["all_users"])<br/>      exclude_groups  = optional(list(string), [])<br/>    }))<br/>    microsoft_authenticator = optional(object({<br/>      enabled             = bool<br/>      disabled_reason     = optional(string)<br/>      include_groups      = optional(list(string), ["all_users"])<br/>      exclude_groups      = optional(list(string), [])<br/>      authentication_mode = optional(string, "any")<br/>      show_app_name       = optional(string)<br/>      show_location       = optional(string)<br/>    }))<br/>    sms = optional(object({<br/>      enabled            = bool<br/>      disabled_reason    = optional(string)<br/>      include_groups     = optional(list(string), ["all_users"])<br/>      exclude_groups     = optional(list(string), [])<br/>      usable_for_sign_in = optional(bool, false)<br/>    }))<br/>    software_oath = optional(object({<br/>      enabled         = bool<br/>      disabled_reason = optional(string)<br/>      include_groups  = optional(list(string), ["all_users"])<br/>      exclude_groups  = optional(list(string), [])<br/>    }))<br/>    temporary_access_pass = optional(object({<br/>      enabled                  = bool<br/>      disabled_reason          = optional(string)<br/>      include_groups           = optional(list(string), ["all_users"])<br/>      exclude_groups           = optional(list(string), [])<br/>      default_lifetime_minutes = optional(number)<br/>      minimum_lifetime_minutes = optional(number)<br/>      maximum_lifetime_minutes = optional(number)<br/>      default_length           = optional(number)<br/>      usable_once              = optional(bool)<br/>    }))<br/>    voice = optional(object({<br/>      enabled              = bool<br/>      disabled_reason      = optional(string)<br/>      include_groups       = optional(list(string), ["all_users"])<br/>      exclude_groups       = optional(list(string), [])<br/>      office_phone_allowed = optional(bool)<br/>    }))<br/>    x509_certificate = optional(object({<br/>      enabled         = bool<br/>      disabled_reason = optional(string)<br/>      include_groups  = optional(list(string), ["all_users"])<br/>      exclude_groups  = optional(list(string), [])<br/>    }))<br/>  })</pre> | `{}` | no |
| <a name="input_policy_migration_state"></a> [policy\_migration\_state](#input\_policy\_migration\_state) | Where the tenant is in moving from the legacy MFA and self-service password reset policies to this<br/>policy: preMigration, migrationInProgress or migrationComplete. At migrationComplete the legacy<br/>policies stop applying, so set it once the methods here cover what they allowed. Null leaves it as<br/>it is. | `string` | `null` | no |
| <a name="input_registration_campaign"></a> [registration\_campaign](#input\_registration\_campaign) | The registration campaign, which prompts users at sign-in to set up a stronger method: state<br/>(default, enabled or disabled), method (microsoftAuthenticator or fido2), snooze\_days (0 to 14; 0<br/>prompts at every sign-in) and the groups it includes (all\_users or group object ids) and excludes.<br/>At default Microsoft runs the campaign and picks the method, the snooze and who it includes, so only<br/>exclude\_groups counts. Null leaves it as it is. | <pre>object({<br/>    state          = string<br/>    method         = optional(string, "microsoftAuthenticator")<br/>    snooze_days    = optional(number, 1)<br/>    include_groups = optional(list(string), ["all_users"])<br/>    exclude_groups = optional(list(string), [])<br/>  })</pre> | `null` | no |
| <a name="input_retry_error_message_regex"></a> [retry\_error\_message\_regex](#input\_retry\_error\_message\_regex) | Regular expressions for errors from Graph to retry on, beyond the ones the provider always retries<br/>(408, 429 and 5xx). Null or an empty list retries only those. Each is looked for in the status, the<br/>error code and the message of an answer that failed, such as "does not exist". One that fits a 404<br/>makes a refresh of something deleted outside Terraform wait until the read timeout. | `list(string)` | `null` | no |
| <a name="input_timeouts"></a> [timeouts](#input\_timeouts) | Timeouts for each call's create, read, update and delete, as Go durations such as 5m. Unset keys use the provider's defaults. | <pre>object({<br/>    create = optional(string)<br/>    delete = optional(string)<br/>    read   = optional(string)<br/>    update = optional(string)<br/>  })</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_disabled_reasons"></a> [disabled\_reasons](#output\_disabled\_reasons) | Each method turned off, by Graph's id, with the reason recorded for it. |
| <a name="output_methods"></a> [methods](#output\_methods) | Each method configured, by Graph's id, and whether it is enabled or disabled. |
| <a name="output_policy_migration_state"></a> [policy\_migration\_state](#output\_policy\_migration\_state) | The policy's migration state, as Graph returned it after the apply. Null when the module does not manage it. |
<!-- END_TF_DOCS -->
