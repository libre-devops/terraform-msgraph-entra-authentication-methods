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

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, and `just docs`. Releasing is also `just`:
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
