variable "org" {
  type = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,5}$", var.org))
    error_message = "org must be 2-6 lowercase letters or digits, starting with a letter."
  }
}
