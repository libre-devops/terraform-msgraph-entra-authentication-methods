# Each method given, written to its configuration in the policy. Every method is part of the tenant's
# one policy, and changes sent at the same moment overwrite each other though Graph accepts them all.
# So there is a resource per method, each waiting for the one before it, rather than one for_each.

resource "msgraph_update_resource" "email" {
  count = contains(keys(local.method_bodies), "Email") ? 1 : 0

  url                     = "${local.configurations_url}/Email"
  api_version             = var.api_version
  body                    = local.method_bodies["Email"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [terraform_data.guard]
}

resource "msgraph_update_resource" "fido2" {
  count = contains(keys(local.method_bodies), "Fido2") ? 1 : 0

  url                     = "${local.configurations_url}/Fido2"
  api_version             = var.api_version
  body                    = local.method_bodies["Fido2"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.email]
}

resource "msgraph_update_resource" "hardware_oath" {
  count = contains(keys(local.method_bodies), "HardwareOath") ? 1 : 0

  url                     = "${local.configurations_url}/HardwareOath"
  api_version             = var.api_version
  body                    = local.method_bodies["HardwareOath"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.fido2]
}

resource "msgraph_update_resource" "microsoft_authenticator" {
  count = contains(keys(local.method_bodies), "MicrosoftAuthenticator") ? 1 : 0

  url                     = "${local.configurations_url}/MicrosoftAuthenticator"
  api_version             = var.api_version
  body                    = local.method_bodies["MicrosoftAuthenticator"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.hardware_oath]
}

resource "msgraph_update_resource" "sms" {
  count = contains(keys(local.method_bodies), "Sms") ? 1 : 0

  url                     = "${local.configurations_url}/Sms"
  api_version             = var.api_version
  body                    = local.method_bodies["Sms"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.microsoft_authenticator]
}

resource "msgraph_update_resource" "software_oath" {
  count = contains(keys(local.method_bodies), "SoftwareOath") ? 1 : 0

  url                     = "${local.configurations_url}/SoftwareOath"
  api_version             = var.api_version
  body                    = local.method_bodies["SoftwareOath"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.sms]
}

resource "msgraph_update_resource" "temporary_access_pass" {
  count = contains(keys(local.method_bodies), "TemporaryAccessPass") ? 1 : 0

  url                     = "${local.configurations_url}/TemporaryAccessPass"
  api_version             = var.api_version
  body                    = local.method_bodies["TemporaryAccessPass"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.software_oath]
}

resource "msgraph_update_resource" "voice" {
  count = contains(keys(local.method_bodies), "Voice") ? 1 : 0

  url                     = "${local.configurations_url}/Voice"
  api_version             = var.api_version
  body                    = local.method_bodies["Voice"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.temporary_access_pass]
}

resource "msgraph_update_resource" "x509_certificate" {
  count = contains(keys(local.method_bodies), "X509Certificate") ? 1 : 0

  url                     = "${local.configurations_url}/X509Certificate"
  api_version             = var.api_version
  body                    = local.method_bodies["X509Certificate"]
  update_method           = "PATCH"
  ignore_missing_property = true

  response_export_values = {
    state = "state"
  }

  retry = local.retry

  timeouts {
    create = var.timeouts.create
    delete = var.timeouts.delete
    read   = var.timeouts.read
    update = var.timeouts.update
  }

  depends_on = [msgraph_update_resource.voice]
}
