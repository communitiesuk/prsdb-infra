resource "aws_wafv2_web_acl" "load_balancer" {
  name        = "${var.environment_name}-load-balancer-waf"
  description = "Web ACL to restrict traffic to load balancer"
  scope       = "REGIONAL"

  default_action {
    allow {}
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "load-balancer-waf"
    sampled_requests_enabled   = false
  }

  dynamic "rule" {
    for_each = var.simulator_host != null ? [{}] : []
    content {
      name     = "block-simulator-config"
      priority = 0

      action {
        block {}
      }

      statement {
        and_statement {
          statement {
            regex_match_statement {
              field_to_match {
                single_header {
                  name = "host"
                }
              }
              regex_string = "^${replace(var.simulator_host, ".", "\\.")}$"
              text_transformation {
                priority = 0
                type     = "LOWERCASE"
              }
            }
          }

          statement {
            regex_match_statement {
              field_to_match {
                uri_path {}
              }
              # Matches "/config" case-insensitively, with or without a trailing slash (e.g. "/CONFIG", "/config/").
              regex_string = "^/config/?$"
              text_transformation {
                priority = 0
                type     = "LOWERCASE"
              }
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "waf-block-simulator-config"
        sampled_requests_enabled   = true
      }
    }
  }

  dynamic "rule" {
    for_each = length(var.detectify_ips) > 0 ? [{}] : []
    content {
      name     = "allow-detectify-scanner"
      priority = var.environment_name == "nft" ? 3 : 1

      action {
        allow {}
      }

      statement {
        ip_set_reference_statement {
          arn = aws_wafv2_ip_set.detectify_ips_regional.arn

          dynamic "ip_set_forwarded_ip_config" {
            for_each = var.environment_name == "nft" ? [{}] : []
            content {
              header_name       = "X-Forwarded-For"
              position          = "LAST"
              fallback_behavior = "NO_MATCH"
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "waf-allow-detectify-scanner"
        sampled_requests_enabled   = true
      }
    }
  }

  rule {
    name     = "validate-cloudfront-header"
    priority = var.environment_name == "nft" ? 1 : 3

    action {
      block {}
    }

    statement {
      not_statement {
        # An or_statement requires at least 2 nested statements, so we only use it when there are simulator-host
        # branches to combine with the CloudFront header check; otherwise we match the header directly.
        dynamic "statement" {
          for_each = var.simulator_host == null ? [{}] : []
          content {
            byte_match_statement {
              field_to_match {
                single_header {
                  name = lower(local.cloudfront_header_name)
                }
              }
              positional_constraint = "EXACTLY"
              search_string         = random_password.cloudfront_header.result
              text_transformation {
                priority = 0
                type     = "NONE"
              }
            }
          }
        }

        dynamic "statement" {
          for_each = var.simulator_host != null ? [var.simulator_host] : []
          iterator = simulator_host
          content {
            or_statement {
              statement {
                byte_match_statement {
                  field_to_match {
                    single_header {
                      name = lower(local.cloudfront_header_name)
                    }
                  }
                  positional_constraint = "EXACTLY"
                  search_string         = random_password.cloudfront_header.result
                  text_transformation {
                    priority = 0
                    type     = "NONE"
                  }
                }
              }

              statement {
                and_statement {
                  statement {
                    regex_match_statement {
                      field_to_match {
                        single_header {
                          name = "host"
                        }
                      }
                      regex_string = "^${replace(simulator_host.value, ".", "\\.")}$"
                      text_transformation {
                        priority = 0
                        type     = "LOWERCASE"
                      }
                    }
                  }

                  statement {
                    ip_set_reference_statement {
                      arn = aws_wafv2_ip_set.simulator_allowed_ips[0].arn
                    }
                  }
                }
              }

              statement {
                and_statement {
                  statement {
                    regex_match_statement {
                      field_to_match {
                        single_header {
                          name = "host"
                        }
                      }
                      regex_string = "^${replace(simulator_host.value, ".", "\\.")}$"
                      text_transformation {
                        priority = 0
                        type     = "LOWERCASE"
                      }
                    }
                  }

                  statement {
                    ip_set_reference_statement {
                      arn = aws_wafv2_ip_set.performance_runner_regional[0].arn
                    }
                  }
                }
              }
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "block-missing-cloudfront-header"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-rules-common-rule-set"
    priority = 4

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
        rule_action_override {
          # This rule blocks request bodies over 8KB in size, but PRSDB needs file uploads so we remove this restriction
          # The default maximum request body size that can be inspected when using cloudfront web ACLs is 16KB, so this
          # does limit the effectiveness of the other rules here. The limit can be increased to up to 64KB if necessary
          # at extra cost.
          # More info here: https://docs.aws.amazon.com/waf/latest/developerguide/web-acl-setting-body-inspection-limit.html
          # We have a separate rule blocking requests that match to ensure only file-upload endpoints accept large requests.
          name = "SizeRestrictions_BODY"
          action_to_use {
            count {}
          }
        }
        rule_action_override {
          # The cross site scripting rule can sometimes give false positives on file uploads because it interprets the
          # data as random characters. https://repost.aws/knowledge-center/waf-upload-blocked-files
          # We have a separate rule blocking requests that match to ensure only file-upload endpoints accept suspicious requests.
          name = "CrossSiteScripting_BODY"
          action_to_use {
            count {}
          }
        }
        rule_action_override {
          # These body-inspection rules can give false positives on file uploads because they interpret the file
          # data as matching patterns. https://repost.aws/knowledge-center/waf-upload-blocked-files
          # We have a separate rule blocking requests that match to ensure only file-upload endpoints accept suspicious requests.
          name = "GenericLFI_BODY"
          action_to_use {
            count {}
          }
        }
        rule_action_override {
          name = "GenericRFI_BODY"
          action_to_use {
            count {}
          }
        }
        rule_action_override {
          name = "EC2MetaDataSSRF_BODY"
          action_to_use {
            count {}
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "waf-block-common-exploit"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "size-constraint-on-file-uploads"
    priority = 5

    action {
      block {
        custom_response {
          response_code = 303
          response_header {
            name  = "Location"
            value = "/error/file-too-large"
          }
        }
      }
    }

    statement {
      regex_match_statement {
        field_to_match {
          single_header {
            name = "content-length"
          }
        }
        # If there are over 9 digits in the Content-Header request, then it's at least a GB
        regex_string = "^.{10}"

        text_transformation {
          priority = 0
          type     = "NONE"
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "content-length-header-too-long"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-rules-known-bad-inputs-rule-set"
    priority = 6

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"

        rule_action_override {
          # These body-inspection rules can give false positives on file uploads because they interpret the file
          # data as matching patterns. https://repost.aws/knowledge-center/waf-upload-blocked-files
          # We have a separate rule blocking requests that match to ensure only file-upload endpoints accept suspicious requests.
          name = "JavaDeserializationRCE_BODY"
          action_to_use {
            count {}
          }
        }
        rule_action_override {
          name = "Log4JRCE_BODY"
          action_to_use {
            count {}
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "waf-block-bad-input-exploit"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-rules-sqli-rule-set"
    priority = 7

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesSQLiRuleSet"
        vendor_name = "AWS"

        rule_action_override {
          # The SQL injection rule can sometimes give false positives on file uploads because it interprets the
          # data as random characters. https://repost.aws/knowledge-center/waf-upload-blocked-files
          # We have a separate rule blocking requests that match to ensure only file-upload endpoints accept suspicious requests.
          name = "SQLi_BODY"
          action_to_use {
            count {}
          }
        }
        rule_action_override {
          # This body-inspection rule can give false positives on file uploads because it interprets the file
          # data as matching patterns. https://repost.aws/knowledge-center/waf-upload-blocked-files
          # We have a separate rule blocking requests that match to ensure only file-upload endpoints accept suspicious requests.
          name = "SQLiExtendedPatterns_BODY"
          action_to_use {
            count {}
          }
        }

        dynamic "rule_action_override" {
          for_each = local.nft_oauth_exceptions ? [1] : []
          content {
            # Random OAuth code/state values can trigger this rule. The later rule blocks other matches.
            name = "SQLi_QUERYARGUMENTS"
            action_to_use {
              count {}
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "waf-block-sql-exploit"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name = "aws-managed-rules-unix-rule-set"
    # This group is applied before the block-counted-rules-on-non-file-upload-requests rule (priority 9) so that its
    # body-inspection label is available to it.
    priority = 8

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesUnixRuleSet"
        vendor_name = "AWS"

        rule_action_override {
          # This body-inspection rule can give false positives on file uploads because it interprets the file
          # data as matching patterns. https://repost.aws/knowledge-center/waf-upload-blocked-files
          # We have a separate rule blocking requests that match to ensure only file-upload endpoints accept suspicious requests.
          name = "UNIXShellCommandsVariables_BODY"
          action_to_use {
            count {}
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "waf-block-unix-exploit"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name = "block-counted-rules-on-non-file-upload-requests"
    # This rule must be applied after the managed rule groups whose body-inspection rules are overridden to count
    # (AWSManagedRulesCommonRuleSet, AWSManagedRulesKnownBadInputsRuleSet, AWSManagedRulesSQLiRuleSet and AWSManagedRulesUnixRuleSet)
    priority = 9

    action {
      block {}
    }

    statement {
      and_statement {
        statement {
          or_statement {
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:core-rule-set:CrossSiteScripting_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:core-rule-set:SizeRestrictions_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:sql-database:SQLi_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:core-rule-set:GenericLFI_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:core-rule-set:GenericRFI_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:core-rule-set:EC2MetaDataSSRF_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:known-bad-inputs:JavaDeserializationRCE_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:known-bad-inputs:Log4JRCE_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:sql-database:SQLiExtendedPatterns_Body"
                scope = "LABEL"
              }
            }
            statement {
              label_match_statement {
                key   = "awswaf:managed:aws:posix-os:UNIXShellCommandsVariables_Body"
                scope = "LABEL"
              }
            }
          }
        }

        statement {
          not_statement {
            statement {
              byte_match_statement {
                positional_constraint = "CONTAINS"
                search_string         = "file-upload"
                field_to_match {
                  uri_path {}
                }
                text_transformation {
                  priority = 0
                  type     = "NONE"
                }
              }
            }
          }
        }
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "block-exempted-non-file-uploads"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "aws-managed-rules-linux-rule-set"
    priority = 10

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesLinuxRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "waf-block-linux-exploit"
      sampled_requests_enabled   = true
    }
  }

  dynamic "rule" {
    for_each = local.nft_oauth_exceptions ? [1] : []
    content {
      # Labels OAuth callback requests so the following rule can exempt them from SQLi query-argument blocking.
      name     = "label-oauth-callbacks"
      priority = 11

      action {
        count {}
      }

      rule_label {
        name = local.oauth_callback_label
      }

      statement {
        and_statement {
          statement {
            byte_match_statement {
              field_to_match {
                method {}
              }
              positional_constraint = "EXACTLY"
              search_string         = "GET"
              text_transformation {
                priority = 0
                type     = "NONE"
              }
            }
          }

          statement {
            or_statement {
              dynamic "statement" {
                for_each = local.oauth_callback_paths
                content {
                  byte_match_statement {
                    field_to_match {
                      uri_path {}
                    }
                    positional_constraint = "EXACTLY"
                    search_string         = statement.value
                    text_transformation {
                      priority = 0
                      type     = "NONE"
                    }
                  }
                }
              }
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "label-oauth-callbacks"
        sampled_requests_enabled   = true
      }
    }
  }

  dynamic "rule" {
    for_each = local.nft_oauth_exceptions && var.nft_council_authorize_host != null ? [var.nft_council_authorize_host] : []
    content {
      name     = "label-nft-council-authorize"
      priority = 12
      action {
        count {}
      }
      rule_label {
        name = local.oauth_callback_label
      }
      statement {
        and_statement {
          statement {
            byte_match_statement {
              field_to_match {
                method {}
              }
              positional_constraint = "EXACTLY"
              search_string         = "GET"
              text_transformation {
                priority = 0
                type     = "NONE"
              }
            }
          }
          statement {
            byte_match_statement {
              field_to_match {
                uri_path {}
              }
              positional_constraint = "EXACTLY"
              search_string         = "/local/internal-access/authorize"
              text_transformation {
                priority = 0
                type     = "NONE"
              }
            }
          }
          statement {
            byte_match_statement {
              field_to_match {
                single_header {
                  name = "host"
                }
              }
              positional_constraint = "EXACTLY"
              search_string         = lower(rule.value)
              text_transformation {
                priority = 0
                type     = "LOWERCASE"
              }
            }
          }
          statement {
            ip_set_reference_statement {
              arn = aws_wafv2_ip_set.performance_runner_regional[0].arn
              ip_set_forwarded_ip_config {
                header_name       = "X-Forwarded-For"
                position          = "LAST"
                fallback_behavior = "NO_MATCH"
              }
            }
          }
        }
      }
      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "label-nft-council-authorize"
        sampled_requests_enabled   = true
      }
    }
  }

  dynamic "rule" {
    for_each = local.nft_oauth_exceptions ? [1] : []
    content {
      # Must be applied after the SQLi managed rule group, whose SQLi_QUERYARGUMENTS rule is overridden to count.
      name     = "block-sqli-query-outside-oauth-callbacks"
      priority = 13

      action {
        block {}
      }

      statement {
        and_statement {
          statement {
            label_match_statement {
              scope = "LABEL"
              key   = "awswaf:managed:aws:sql-database:SQLi_QueryArguments"
            }
          }

          statement {
            not_statement {
              statement {
                label_match_statement {
                  scope = "LABEL"
                  key   = local.oauth_callback_label
                }
              }
            }
          }

          # The NFT One Login simulator's authorize endpoint, only for the performance runner.
          dynamic "statement" {
            for_each = var.environment_name == "nft" && var.simulator_host != null ? [1] : []
            content {
              not_statement {
                statement {
                  and_statement {
                    statement {
                      byte_match_statement {
                        field_to_match {
                          method {}
                        }
                        positional_constraint = "EXACTLY"
                        search_string         = "GET"
                        text_transformation {
                          priority = 0
                          type     = "NONE"
                        }
                      }
                    }

                    statement {
                      byte_match_statement {
                        field_to_match {
                          uri_path {}
                        }
                        positional_constraint = "EXACTLY"
                        search_string         = "/authorize"
                        text_transformation {
                          priority = 0
                          type     = "NONE"
                        }
                      }
                    }

                    statement {
                      byte_match_statement {
                        field_to_match {
                          single_header {
                            name = "host"
                          }
                        }
                        positional_constraint = "EXACTLY"
                        search_string         = var.simulator_host
                        text_transformation {
                          priority = 0
                          type     = "LOWERCASE"
                        }
                      }
                    }

                    statement {
                      ip_set_reference_statement {
                        arn = aws_wafv2_ip_set.performance_runner_regional[0].arn
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "block-sqli-query-outside-oauth-callbacks"
        sampled_requests_enabled   = true
      }
    }
  }
}

resource "aws_wafv2_ip_set" "detectify_ips_regional" {
  name               = "waf-detectify-ip-set-regional-${var.environment_name}"
  scope              = "REGIONAL"
  ip_address_version = "IPV4"
  addresses          = var.detectify_ips
}

resource "aws_wafv2_ip_set" "simulator_allowed_ips" {
  count = var.simulator_host != null ? 1 : 0

  name               = "waf-simulator-allowed-ip-set-${var.environment_name}"
  scope              = "REGIONAL"
  ip_address_version = "IPV4"
  addresses          = concat(var.simulator_allowed_ips, var.simulator_regional_nat_gateway_ips)
}

resource "aws_wafv2_ip_set" "performance_runner_regional" {
  count = var.simulator_host != null ? 1 : 0

  name               = "waf-performance-runner-regional-nft"
  scope              = "REGIONAL"
  ip_address_version = "IPV4"
  addresses          = []

  lifecycle {
    ignore_changes = [addresses]
  }
}