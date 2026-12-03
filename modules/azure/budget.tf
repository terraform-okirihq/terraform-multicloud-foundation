# Budget on the deployment's resource group, filtered by the deployment tag in
# case the group is shared. Azure budgets use the billing account's currency,
# so budget.currency is not used here. Resource group Owners are always
# notified, in addition to monitoring.alert_emails.
locals {
  budget_enabled = local.budget.monthly_amount != null

  # Actual spend at each threshold, plus forecasted spend reaching 100%.
  budget_notifications = concat(
    [for t in local.budget.thresholds : { threshold = t, type = "ACTUAL" }],
    [{ threshold = 100, type = "FORECASTED" }],
  )
}

# Records when the budget was created; Azure budgets start on the first day of
# that month. (plantimestamp() is not usable here: Terraform 1.9 evaluates it
# as 0001-01-01 during validation.)
resource "time_static" "budget" {
  count = local.budget_enabled ? 1 : 0
}

resource "azurerm_consumption_budget_resource_group" "this" {
  count = local.budget_enabled ? 1 : 0

  name              = "budget-${local.name_prefix}"
  resource_group_id = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${local.resource_group_name}"
  amount            = local.budget.monthly_amount
  time_grain        = "Monthly"

  time_period {
    start_date = formatdate("YYYY-MM-01'T'00:00:00Z", time_static.budget[0].rfc3339)
  }

  filter {
    tag {
      name   = "deployment"
      values = [local.name_prefix]
    }
  }

  dynamic "notification" {
    for_each = local.budget_notifications
    content {
      enabled        = true
      threshold      = notification.value.threshold
      operator       = "GreaterThan"
      threshold_type = notification.value.type == "ACTUAL" ? "Actual" : "Forecasted"
      contact_emails = local.monitoring.alert_emails
      contact_roles  = ["Owner"]
    }
  }

  lifecycle {
    # The start month is fixed at creation.
    ignore_changes = [time_period]
  }

  depends_on = [azurerm_resource_group.this]
}
