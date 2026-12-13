# check blocks run after every plan and apply and warn, without blocking, when a setting goes
# against Microsoft's own advice. Each can be the right call; the warning makes it a visible one.

# SMS and voice are the weakest methods: numbers can be ported or intercepted. Microsoft advises
# moving users to Authenticator or passkeys.
check "phone_methods_are_visible" {
  assert {
    condition     = !try(var.methods.sms.enabled, false) && !try(var.methods.voice.enabled, false)
    error_message = "SMS or voice is turned on. Microsoft advises Microsoft Authenticator or passkeys instead: phone numbers can be ported or intercepted."
  }
}

# SMS sign-in makes a phone number the whole sign-in, with no password.
check "no_sms_sign_in" {
  assert {
    condition     = !try(var.methods.sms.usable_for_sign_in, false)
    error_message = "methods.sms usable_for_sign_in lets a phone number be the whole sign-in. Keep it for frontline workers who need it, through include_groups."
  }
}
