output "disabled_reasons" {
  description = "Each method turned off, with its reason."
  value       = module.authentication_methods.disabled_reasons
}

output "methods" {
  description = "Each method configured and its state."
  value       = module.authentication_methods.methods
}
