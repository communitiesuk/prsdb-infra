mock_provider "aws" {}

mock_provider "aws" {
  alias = "us-east-1"
}

mock_provider "random" {}

variables {
  ssl_certs_created              = false
  public_subnet_ids              = ["subnet-12345678", "subnet-87654321"]
  vpc_id                         = "vpc-12345678"
  application_port               = 8080
  cloudfront_domain_names        = ["nft.example.com"]
  load_balancer_domain_name      = "lb.example.com"
  cloudwatch_log_expiration_days = 60
  use_aws_shield_advanced        = false
}

run "production_retains_managed_sql_rule" {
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
    environment_name           = "production"
    simulator_host             = "lb.example.com"
    nft_council_authorize_host = "council.example.com"
  }

  assert {
    condition = alltrue([
      for acl in [aws_wafv2_web_acl.main, aws_wafv2_web_acl.load_balancer] :
      !contains([for rule in acl.rule : rule.name], "label-oauth-callbacks") &&
      !contains([for rule in acl.rule : rule.name], "label-nft-council-authorize") &&
      !contains([for rule in acl.rule : rule.name], "block-sqli-query-outside-oauth-callbacks")
    ])
    error_message = "OAuth exceptions must not alter production WAF rules."
  }

  assert {
    condition = alltrue([
      for acl in [aws_wafv2_web_acl.main, aws_wafv2_web_acl.load_balancer] :
      !contains(flatten([
        for rule in acl.rule : [
          for statement in rule.statement : [
            for group in statement.managed_rule_group_statement : [
              for override in group.rule_action_override : override.name
            ]
          ]
        ] if rule.name == "aws-managed-rules-sqli-rule-set"
      ]), "SQLi_QUERYARGUMENTS")
    ])
    error_message = "The managed SQL query-argument rule must retain its original production action."
  }

}

run "nft_without_simulator_keeps_managed_sql_rule" {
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
    environment_name           = "nft"
    nft_council_authorize_host = "council.example.com"
  }

  assert {
    condition = alltrue([
      for acl in [aws_wafv2_web_acl.main, aws_wafv2_web_acl.load_balancer] :
      !contains([for rule in acl.rule : rule.name], "label-oauth-callbacks") &&
      !contains([for rule in acl.rule : rule.name], "label-nft-council-authorize") &&
      !contains([for rule in acl.rule : rule.name], "block-sqli-query-outside-oauth-callbacks")
    ])
    error_message = "Without a configured simulator there must be no NFT exceptions."
  }
}

run "nft_enables_guarded_exceptions" {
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
    environment_name           = "nft"
    simulator_host             = "lb.example.com"
    nft_council_authorize_host = "council.example.com"
  }

  assert {
    condition = alltrue([
      for acl in [aws_wafv2_web_acl.main, aws_wafv2_web_acl.load_balancer] :
      contains([for rule in acl.rule : rule.name], "label-oauth-callbacks") &&
      contains([for rule in acl.rule : rule.name], "label-nft-council-authorize") &&
      contains([for rule in acl.rule : rule.name], "block-sqli-query-outside-oauth-callbacks")
    ])
    error_message = "NFT must label authorized OAuth requests and block other SQLi matches."
  }

  assert {
    condition = alltrue([
      for acl in [aws_wafv2_web_acl.main, aws_wafv2_web_acl.load_balancer] :
      contains(flatten([
        for rule in acl.rule : [
          for statement in rule.statement : [
            for group in statement.managed_rule_group_statement : [
              for override in group.rule_action_override : override.name
            ]
          ]
        ] if rule.name == "aws-managed-rules-sqli-rule-set"
      ]), "SQLi_QUERYARGUMENTS")
    ])
    error_message = "NFT must count the managed SQL query-argument rule before selectively blocking its matches."
  }

  assert {
    condition = alltrue([
      for acl in [aws_wafv2_web_acl.main, aws_wafv2_web_acl.load_balancer] :
      one([for rule in acl.rule : rule.priority if rule.name == "label-oauth-callbacks"]) <
      one([for rule in acl.rule : rule.priority if rule.name == "block-sqli-query-outside-oauth-callbacks"]) &&
      one([for rule in acl.rule : rule.priority if rule.name == "label-nft-council-authorize"]) <
      one([for rule in acl.rule : rule.priority if rule.name == "block-sqli-query-outside-oauth-callbacks"])
    ])
    error_message = "NFT exception labels must be applied before the SQLi re-blocking rule."
  }

  assert {
    condition = alltrue([
      for acl in [aws_wafv2_web_acl.main, aws_wafv2_web_acl.load_balancer] :
      alltrue([
        for expected in ["GET", "/local/internal-access/authorize", "council.example.com"] :
        contains(flatten([
          for rule in acl.rule : [
            for outer in rule.statement : [
              for conjunction in outer.and_statement : [
                for statement in conjunction.statement : [
                  for match in statement.byte_match_statement : match.search_string
                ]
              ]
            ]
          ] if rule.name == "label-nft-council-authorize"
        ]), expected)
      ]) &&
      length(flatten([
        for rule in acl.rule : [
          for outer in rule.statement : [
            for conjunction in outer.and_statement : [
              for statement in conjunction.statement : statement.ip_set_reference_statement
            ]
          ]
        ] if rule.name == "label-nft-council-authorize"
      ])) == 1
    ])
    error_message = "The council exception must require the exact method, path, host and performance-runner IP set."
  }

  assert {
    condition = alltrue(flatten([
      for rule in aws_wafv2_web_acl.load_balancer.rule : [
        for outer in rule.statement : [
          for conjunction in outer.and_statement : [
            for statement in conjunction.statement : [
              for ip in statement.ip_set_reference_statement : [
                for forwarded in ip.ip_set_forwarded_ip_config :
                forwarded.header_name == "X-Forwarded-For" &&
                forwarded.position == "LAST" &&
                forwarded.fallback_behavior == "NO_MATCH"
              ]
            ]
          ]
        ]
      ] if rule.name == "label-nft-council-authorize"
      ])) && length(flatten([
      for rule in aws_wafv2_web_acl.load_balancer.rule : [
        for outer in rule.statement : [
          for conjunction in outer.and_statement : [
            for statement in conjunction.statement : [
              for ip in statement.ip_set_reference_statement : ip.ip_set_forwarded_ip_config
            ]
          ]
        ]
      ] if rule.name == "label-nft-council-authorize"
    ])) == 1
    error_message = "The regional WAF must use the last forwarded client IP and fail closed if it is missing."
  }
}
