# Runbooks in the out-of-hours playbook, linked from the description of each alarm that pages, so the Rootly
# alert links straight to it.
locals {
  ooh_runbook_base_url = "https://mhclgdigital.atlassian.net/wiki/spaces/PDDH/pages"
  ooh_runbooks = {
    r1_external_health_check = "${local.ooh_runbook_base_url}/1152090210"
    r2_no_healthy_hosts      = "${local.ooh_runbook_base_url}/1151959147"
    r3_5xx_errors            = "${local.ooh_runbook_base_url}/1152450600"
    r5_rds_cpu               = "${local.ooh_runbook_base_url}/1152057465"
    r6_rds_storage           = "${local.ooh_runbook_base_url}/1152417806"
    r8_console_login         = "${local.ooh_runbook_base_url}/1152417824"
    r10_cloudtrail_changes   = "${local.ooh_runbook_base_url}/1152516123"
    r11_organization_change  = "${local.ooh_runbook_base_url}/1152122999"
    r13_backups_at_risk      = "${local.ooh_runbook_base_url}/1152385039"
    r15_security_changes     = "${local.ooh_runbook_base_url}/1152188664"
    # TODO PDJB-2406: add R7 (RDS connections, 1152548887) and R11 (root account usage) for the alarms added in #455,
    # and link them from those alarms' descriptions
  }
}