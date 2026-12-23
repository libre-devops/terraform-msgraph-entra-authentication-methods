<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

Passkeys (FIDO2) with self-service registration, Microsoft Authenticator showing the app and the
location in each prompt, one-time Temporary Access Passes, and the registration campaign left to
Microsoft. It turns nothing off, since switching off a method in a shared test tenant can lock its
test users out: see the module README for that. Destroying it leaves the methods as applied: run it
in a test tenant.

To see how it behaves:

1. Apply it, and plan again: no changes. The methods are written one after another.
2. Change `maximum_lifetime_minutes` to `240`: the plan changes that one method.
3. Change the pass length in the admin center, and plan: Terraform shows it and puts it back.
4. Remove a method, and plan: it leaves the state and keeps its settings in the tenant.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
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
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0, < 2.0.0 |
| <a name="requirement_msgraph"></a> [msgraph](#requirement\_msgraph) | >= 0.6.0, < 1.0.0 |

## Providers

No providers.

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_authentication_methods"></a> [authentication\_methods](#module\_authentication\_methods) | ../.. | n/a |

## Resources

No resources.

## Inputs

No inputs.

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_disabled_reasons"></a> [disabled\_reasons](#output\_disabled\_reasons) | Each method turned off, with its reason. |
| <a name="output_methods"></a> [methods](#output\_methods) | Each method configured and its state. |
<!-- END_TF_DOCS -->
