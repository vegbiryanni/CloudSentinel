variable "aws_region" {
  description = "AWS region in which CloudSentinel is deployed."
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Short prefix used for CloudSentinel resource names."
  type        = string
  default     = "cloudsentinel"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.project_name))
    error_message = "project_name must be 3-21 lowercase letters, digits, or hyphens and start with a letter."
  }
}

variable "alert_email" {
  description = "Email address that receives GuardDuty findings with severity 7 or higher. Leave empty to deploy without an email subscription."
  type        = string
  default     = ""

  validation {
    condition     = var.alert_email == "" || can(regex("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$", var.alert_email))
    error_message = "alert_email must be empty or a valid email address."
  }
}

variable "tags" {
  description = "Tags applied to supported resources."
  type        = map(string)
  default = {
    Project   = "CloudSentinel"
    ManagedBy = "Terraform"
  }
}

