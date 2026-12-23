variable "sops_age_key" {
  description = "Age private key; encrypts the Tofu state"
  type        = string
  sensitive   = true
}
