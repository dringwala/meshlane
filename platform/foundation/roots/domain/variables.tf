variable "config" {
  description = "The environment's foundation configuration, typed and checked by modules/foundation-config. See ../example.tfvars.json."
  type        = any
}

variable "domain" {
  description = "Which entry of config.domains to apply."
  type        = string
}
