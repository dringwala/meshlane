variable "org" {
  type = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,5}$", var.org))
    error_message = "org must be 2-6 lowercase letters or digits, starting with a letter."
  }
}

variable "purpose" {
  type = string

  validation {
    condition     = length(var.purpose) <= 20 && can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.purpose))
    error_message = "purpose must be a slug of at most 20 characters."
  }
}

variable "kms_key_arn" {
  type = string
}

variable "versioned" {
  type    = bool
  default = false
}

variable "expire_after_days" {
  description = "Delete current objects after this many days. Null keeps them."
  type        = number
  default     = null
}
