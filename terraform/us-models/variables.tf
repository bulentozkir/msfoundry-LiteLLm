variable "subscription_id" {
  description = "Subscription containing the existing Foundry account and AI Gateway."
  type        = string
  default     = "fb7dfa70-78b9-4e56-8d2d-fa2eff765241"
}

variable "resource_group_name" {
  description = "Existing resource group; this root does not manage it."
  type        = string
  default     = "rg-foundry-aigateway"
}

variable "foundry_account_name" {
  description = "Existing Central US Foundry account."
  type        = string
  default     = "bulento-3340-centralus-resource"
}

variable "astra_foundry_account_name" {
  description = "Existing private East US 2 Foundry account for GPT-6.3 Astra."
  type        = string
  default     = "fdry-aigw-us-c2yj6j"
}

variable "gateway_name" {
  description = "Existing dedicated AI Gateway in East US 2."
  type        = string
  default     = "aigw-us-c2yj6j"
}

variable "claude_provider_data" {
  description = "Existing real Anthropic Marketplace attestation, supplied through a protected process environment. Never commit it."
  type = object({
    organizationName = string
    countryCode      = string
    industry         = string
  })
  sensitive = true
  ephemeral = true
  nullable  = false

  validation {
    condition = (
      can(regex("\\S", var.claude_provider_data.organizationName)) &&
      can(regex("^[A-Z]{2}$", var.claude_provider_data.countryCode)) &&
      contains(["technology", "finance", "healthcare", "education", "retail", "manufacturing", "government", "media", "other"], var.claude_provider_data.industry)
    )
    error_message = "Supply the existing real organization attestation, an uppercase country code, and a supported lowercase industry."
  }
}
