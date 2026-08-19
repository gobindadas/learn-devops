# =============================================================
# terraform.tfvars -- Variable values for this environment
# =============================================================
# This file is automatically loaded by Terraform.
# In enterprise, you typically have one tfvars file per
# environment:
#
#   terraform apply -var-file="environments/dev.tfvars"
#   terraform apply -var-file="environments/staging.tfvars"
#   terraform apply -var-file="environments/prod.tfvars"
#
# IMPORTANT: Do NOT put secrets in this file if it is committed
# to version control. Use environment variables, Vault, or
# your CI/CD system's secret management instead.
# =============================================================

user_name        = "DevOps Learner"
greeting_prefix  = "Welcome"
environment      = "dev"
project_name     = "learn-terraform"
app_version      = 1

feature_flags = {
  dark_mode       = true
  beta_features   = true   # enable beta in dev
  audit_logging   = true
}

notification_config = {
  enabled    = true
  channel    = "#dev-notifications"
  on_failure = true
  on_success = false
}
