variable "ssl_certs_created" {
  description = "Indicates whether ssl certificates have already been manually created"
  type        = bool
}

variable "environment_name" {
  description = "must be one of: integration, test, nft, or production"
  type        = string
  validation {
    condition     = contains(["integration", "test", "nft", "production"], var.environment_name)
    error_message = "Environment must be one of: integration, test"
  }
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "The ids of all the public subnets"
}

variable "cloudfront_certificate_arn" {
  type        = string
  description = "The arn of the certificate to be associated with the cloudfront distribution"
  default     = null
}

variable "load_balancer_certificate_arn" {
  type        = string
  description = "The arn of the certificate to be associated with the load balancer HTTPS listener"
  default     = null
}

variable "vpc_id" {
  type        = string
  description = "The ID of the VPC to be associated with."
}

variable "application_port" {
  type        = number
  description = "The network port the application runs on"
}

# TODO: PRSD-574 - Reinstate when ECS has been configured
# variable "ecs_security_group_id" {
#   type        = string
#   description = "The id of the ecs security group for ecs egress"
# }

variable "cloudfront_domain_names" {
  type        = list(string)
  description = "All MHCLG delegated domain names for cloudfront"
}

variable "load_balancer_domain_name" {
  type        = string
  description = "MHCLG delegated domain name for alb"
}

variable "simulator_host" {
  type        = string
  description = "Direct ALB hostname used by the NFT One Login simulator"
  default     = null
}

variable "simulator_allowed_ips" {
  type        = list(string)
  description = "Static IPv4 CIDRs permitted to call the simulator directly"
  default     = []
}

variable "simulator_regional_nat_gateway_ips" {
  type        = list(string)
  description = "IPv4 CIDRs for the regional NAT gateway EIPs permitted to call the simulator"
  default     = []
}

variable "url_rewriter_extra_exceptions" {
  type        = list(string)
  description = "Additional top-level path segments that the URL rewriter should leave unchanged"
  default     = []

  validation {
    condition = alltrue([
      for segment in var.url_rewriter_extra_exceptions :
      can(regex("^[A-Za-z0-9][A-Za-z0-9_-]*$", segment))
    ])
    error_message = "Each URL rewriter exception must start with an alphanumeric character and contain only alphanumeric characters, underscores, or hyphens."
  }
}

variable "geolocation_allow_list" {
  type        = list(string)
  description = "List of allowed locations - geo restrictions disabled when set to null"
  default     = null
}

variable "ip_allowlist" {
  type        = list(string)
  description = "List of allowed IPs - if empty then no ip restrictions are applied"
  default     = []
}

variable "local_council_ip_restriction" {
  description = "Public landlord hostname and allowed IPv4 CIDRs for all other hosts; null disables the restriction"
  type = object({
    public_host = string
    allowlist   = list(string)
  })
  default = null
}

variable "ip_restriction_redirect_url" {
  type        = string
  description = "URL to redirect non-allowlisted IPs to - plain 403 response used when null"
  default     = null
}

variable "detectify_ips" {
  type        = list(string)
  description = "Detectify scanner IPs to allow through WAF without managed rule evaluation"
  default     = []
}

variable "cloudwatch_log_expiration_days" {
  type        = number
  description = "Number of days to retain cloudwatch logs for"
}

variable "use_aws_shield_advanced" {
  type        = bool
  description = "Indicates whether AWS Shield Advanced should be enabled"
}

variable "maintenance_mode_on" {
  type        = bool
  description = "Indicates whether maintenance mode is on"
  default     = false
}

variable "external_health_check_host" {
  type        = string
  description = "Public hostname to run a Route 53 HTTPS health check against at /healthcheck, or null to skip the external health check"
  default     = null

  validation {
    condition     = var.external_health_check_host == null || can(regex("^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$", var.external_health_check_host))
    error_message = "The external health check host must be a bare lowercase hostname, without a scheme, port or path."
  }
}