mock_provider "aws" {}
mock_provider "aws" {
  alias = "us-east-1"
}
mock_provider "random" {}

variables {
  environment_name               = "production"
  ssl_certs_created              = false
  public_subnet_ids              = ["subnet-12345678", "subnet-87654321"]
  vpc_id                         = "vpc-12345678"
  application_port               = 8080
  cloudfront_domain_names        = ["register.example.gov.uk", "council.example.gov.uk"]
  load_balancer_domain_name      = "lb.example.gov.uk"
  cloudwatch_log_expiration_days = 30
  use_aws_shield_advanced        = false
}

run "council_restricted_when_global_restriction_disabled" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  variables {
    ip_allowlist = []
    local_council_ip_restriction = {
      public_host = "register.example.gov.uk"
      allowlist   = ["192.0.2.1/32"]
    }
  }

  assert {
    condition     = aws_wafv2_ip_set.local_council_allowed_ips[0].addresses == toset(["192.0.2.1/32"])
    error_message = "The council allowlist must remain populated when global IP restrictions are disabled."
  }

  assert {
    condition = length([
      for r in aws_wafv2_web_acl.main.rule : r
      if r.name == "local-council-ip-allowlist" && r.priority > 2
      ]) == 1 && length([
      for r in aws_wafv2_web_acl.main.rule : r if r.name == "ip-allowlist"
    ]) == 0
    error_message = "The council restriction must be present after the global restriction even when the latter is disabled."
  }

  assert {
    condition = length([
      for s in one([
        for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
      ]).statement[0].and_statement[0].statement : s
      if try(length(s.not_statement[0].statement[0].regex_match_statement) == 1, false)
    ]) == 1
    error_message = "The rule must exclude the landlord hostname using a NOT statement."
  }

  assert {
    condition = try(one(one(one([
      for s in one([
        for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
      ]).statement[0].and_statement[0].statement : s
      if try(length(s.not_statement[0].statement[0].regex_match_statement) == 1, false)
      ]).not_statement[0].statement[0].regex_match_statement[0].field_to_match).single_header).name == "host" && one(one([
      for s in one([
        for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
      ]).statement[0].and_statement[0].statement : s
      if try(length(s.not_statement[0].statement[0].regex_match_statement) == 1, false)
    ]).not_statement[0].statement[0].regex_match_statement[0].text_transformation).type == "LOWERCASE", false)
    error_message = "The landlord hostname exception must match the Host header case-insensitively."
  }

  assert {
    condition = alltrue([
      for host in ["register.example.gov.uk", "REGISTER.EXAMPLE.GOV.UK:443", "register.example.gov.uk:80", "register.example.gov.uk.", "register.example.gov.uk.:443", "register.example.gov.uk.:80"] :
      can(regex(try(one([
        for s in one([
          for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
        ]).statement[0].and_statement[0].statement : s
        if try(length(s.not_statement[0].statement[0].regex_match_statement) == 1, false)
      ]).not_statement[0].statement[0].regex_match_statement[0].regex_string, "^$"), lower(host)))
      ]) && alltrue([
      for host in ["council.example.gov.uk", "council.example.gov.uk.", "example.cloudfront.net", "register.example.gov.uk.attacker.example", "sub.register.example.gov.uk", "register.example.gov.uk:8080"] :
      !can(regex(try(one([
        for s in one([
          for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
        ]).statement[0].and_statement[0].statement : s
        if try(length(s.not_statement[0].statement[0].regex_match_statement) == 1, false)
      ]).not_statement[0].statement[0].regex_match_statement[0].regex_string, ".*"), lower(host)))
    ])
    error_message = "Only the exact landlord hostname, with an optional trailing dot or standard HTTP(S) port, should be exempt."
  }

  assert {
    condition = length([
      for s in one([
        for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
      ]).statement[0].and_statement[0].statement : s
      if try(length(s.not_statement[0].statement[0].ip_set_reference_statement) == 1, false)
    ]) == 1
    error_message = "The council rule must block requests whose IP is not in the council IP set."
  }

  assert {
    condition = alltrue([
      for request in [
        { host = "register.example.gov.uk", ip = "198.51.100.1/32", blocked = false },
        { host = "council.example.gov.uk", ip = "198.51.100.1/32", blocked = true },
        { host = "council.example.gov.uk.", ip = "198.51.100.1/32", blocked = true },
        { host = "example.cloudfront.net", ip = "198.51.100.1/32", blocked = true },
        { host = "council.example.gov.uk", ip = "192.0.2.1/32", blocked = false },
        ] : (
        !contains(aws_wafv2_ip_set.local_council_allowed_ips[0].addresses, request.ip) &&
        !can(regex(try(one([
          for s in one([
            for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
          ]).statement[0].and_statement[0].statement : s
          if try(length(s.not_statement[0].statement[0].regex_match_statement) == 1, false)
        ]).not_statement[0].statement[0].regex_match_statement[0].regex_string, ".*"), lower(request.host)))
      ) == request.blocked
    ])
    error_message = "The restriction must block non-allowlisted IPs on non-landlord hosts only."
  }

  assert {
    condition = one([
      for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
    ]).action[0].block[0].custom_response[0].response_code == 403
    error_message = "The council rule must block non-allowlisted IPs with a 403 response."
  }
}

run "council_restricted_when_global_restriction_enabled" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  variables {
    ip_allowlist = ["192.0.2.1/32"]
    local_council_ip_restriction = {
      public_host = "register.example.gov.uk"
      allowlist   = ["192.0.2.1/32"]
    }
  }

  assert {
    condition = length([
      for r in aws_wafv2_web_acl.main.rule : r if r.name == "ip-allowlist" && r.priority == 2
      ]) == 1 && length([
      for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist" && r.priority > 2
    ]) == 1
    error_message = "The council rule must be evaluated after the existing global restriction."
  }
}

run "council_restriction_not_configured" {
  command = plan

  module {
    source = "../modules/frontdoor"
  }
  providers = {
    aws           = aws
    aws.us-east-1 = aws.us-east-1
    random        = random
  }

  assert {
    condition = length(aws_wafv2_ip_set.local_council_allowed_ips) == 0 && length([
      for r in aws_wafv2_web_acl.main.rule : r if r.name == "local-council-ip-allowlist"
    ]) == 0
    error_message = "Environments without a council restriction must not create the rule or IP set."
  }
}
