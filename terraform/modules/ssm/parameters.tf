# Resource - specific parameters are to be created in their respective modules

resource "aws_ssm_parameter" "one_login_public_key" {
  name  = "${var.environment_name}-one-login-public-key"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "one_login_client_id" {
  name  = "${var.environment_name}-one-login-client-id"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "one_login_issuer_url" {
  name  = "${var.environment_name}-one-login-issuer-url"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "one_login_did_url" {
  name  = "${var.environment_name}-one-login-did-url"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "internal_access_client_id" {
  name  = "${var.environment_name}-internal-access-client-id"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "internal_access_issuer_url" {
  name  = "${var.environment_name}-internal-access-issuer-url"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "epc_register_client_id" {
  name  = "${var.environment_name}-prsdb-epc-client-id"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "epc_register_token_uri" {
  name  = "${var.environment_name}-prsdb-epc-token-uri"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "epc_register_base_url" {
  name  = "${var.environment_name}-prsdb-epc-register-base-url"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "epc_certificate_base_url" {
  name  = "${var.environment_name}-prsdb-epc-certificate-base-url"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "encoded_client_id" {
  name  = "${var.environment_name}-prsdb-encoded-client-id"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "encoded_base_url" {
  name  = "${var.environment_name}-prsdb-encoded-base-url"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "landlord_base_url" {
  name  = "${var.environment_name}-prsdb-landlord-base-url"
  type  = "String"
  value = var.landlord_base_url
}

resource "aws_ssm_parameter" "local_council_base_url" {
  name  = "${var.environment_name}-prsdb-local-council-base-url"
  type  = "String"
  value = var.local_council_base_url
}

resource "aws_ssm_parameter" "plausible_site_id" {
  name  = "${var.environment_name}-prsdb-plausible-site-id"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "plausible_domain_id" {
  name  = "${var.environment_name}-prsdb-plausible-domain-id"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "plausible_transaction_event_start_date" {
  name  = "${var.environment_name}-prsdb-plausible-transaction-event-start-date"
  type  = "String"
  value = "2099-01-01" # Far-future default keeps the metric on the legacy method; set the real go-live date manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "sentry_uptime_monitor_id" {
  name  = "${var.environment_name}-prsdb-sentry-uptime-monitor-id"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "beta_feedback_team_email_address" {
  name  = "${var.environment_name}-prsdb-beta-feedback-team-email-address"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "annual_payment_amount_in_pence" {
  name  = "${var.environment_name}-prsdb-gov-uk-pay-annual-payment-amount-in-pence"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "gratis_period_end_date" {
  name  = "${var.environment_name}-prsdb-gov-uk-pay-gratis-period-end-date"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "gov_uk_pay_manual_intervention_email_address" {
  name  = "${var.environment_name}-prsdb-gov-uk-pay-manual-intervention-email-address"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "gds_start_page_url" {
  name  = "${var.environment_name}-prsdb-gds-start-page-url"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}

resource "aws_ssm_parameter" "notify_allowlist_fallback_email_address" {
  count = var.environment_name == "production" ? 0 : 1

  name  = "${var.environment_name}-prsdb-notify-allowlist-fallback-email-address"
  type  = "String"
  value = "default_to_be_set_manually" # To be set manually on AWS

  lifecycle {
    ignore_changes = [value]
  }
}
