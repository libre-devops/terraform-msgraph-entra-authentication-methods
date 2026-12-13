module "authentication_methods" {
  source = "../.."

  # The smallest valid call: Microsoft Authenticator on for everyone with any kind of notification,
  # which is where Microsoft leaves a new tenant, so applying it to one changes nothing.
  methods = {
    microsoft_authenticator = { enabled = true }
  }
}
