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
