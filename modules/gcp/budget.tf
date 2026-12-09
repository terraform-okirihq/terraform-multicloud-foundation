# Billing budget scoped to this project and the deployment label. Requires the
# billingbudgets.googleapis.com API and the Billing Account Costs Manager role
# on the billing account. budget.currency must match the billing account's.
locals {
  budget_enabled = local.budget.monthly_amount != null

  # Actual spend at each threshold, plus forecasted spend reaching 100%.
  budget_notifications = concat(
    [for t in local.budget.thresholds : { threshold = t, type = "ACTUAL" }],
    [{ threshold = 100, type = "FORECASTED" }],
  )
}

resource "google_billing_budget" "this" {
  count = local.budget_enabled ? 1 : 0

  billing_account = coalesce(var.billing_account, "unset")
  display_name    = substr("${local.name_prefix} monthly", 0, 60)

  budget_filter {
    projects        = ["projects/${data.google_project.this.number}"]
    labels          = { deployment = local.labels["deployment"] }
    calendar_period = "MONTH"
  }

  amount {
    specified_amount {
      currency_code = local.budget.currency
      units         = tostring(floor(local.budget.monthly_amount))
      nanos         = floor((local.budget.monthly_amount - floor(local.budget.monthly_amount)) * 1000000000)
    }
  }

  dynamic "threshold_rules" {
    for_each = local.budget_notifications
    content {
      threshold_percent = threshold_rules.value.threshold / 100
      spend_basis       = threshold_rules.value.type == "ACTUAL" ? "CURRENT_SPEND" : "FORECASTED_SPEND"
    }
  }

  all_updates_rule {
    monitoring_notification_channels = local.notification_channels
    # Billing admins still get emails when no alert addresses are configured.
    disable_default_iam_recipients = length(local.notification_channels) > 0
  }

  lifecycle {
    precondition {
      condition     = var.billing_account != null
      error_message = "GCP budgets need billing_account (XXXXXX-XXXXXX-XXXXXX)."
    }
  }
}
