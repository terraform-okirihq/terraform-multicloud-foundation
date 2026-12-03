# AWS Budgets is account-wide; the filter limits it to resources tagged with
# this deployment. Activate "deployment" as a cost allocation tag in the
# Billing console so AWS can filter on it.
locals {
  budget_enabled = local.budget.monthly_amount != null

  # Actual spend at each threshold, plus forecasted spend reaching 100%.
  budget_notifications = concat(
    [for t in local.budget.thresholds : { threshold = t, type = "ACTUAL" }],
    [{ threshold = 100, type = "FORECASTED" }],
  )
}

resource "aws_budgets_budget" "this" {
  count = local.budget_enabled ? 1 : 0

  name         = "${local.name_prefix}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(local.budget.monthly_amount)
  limit_unit   = local.budget.currency
  time_unit    = "MONTHLY"
  tags         = local.tags

  cost_filter {
    name   = "TagKeyValue"
    values = [format("user:deployment$%s", local.name_prefix)]
  }

  dynamic "notification" {
    for_each = length(local.monitoring.alert_emails) > 0 ? local.budget_notifications : []
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value.type
      subscriber_email_addresses = local.monitoring.alert_emails
    }
  }
}
