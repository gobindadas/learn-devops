# =============================================================
# Outputs -- Values exposed after terraform apply
# =============================================================
# Outputs serve three purposes:
#   1. Display useful info to the operator after apply
#   2. Pass values between modules (child -> parent)
#   3. Store queryable data in the state for other configs
#      (via terraform_remote_state data source)
#
# Run `terraform output` after apply to see these values.
# Run `terraform output -json` for machine-readable format.
# =============================================================

# -------------------------------------------------------------
# Basic output
# -------------------------------------------------------------
output "greeting_file_path" {
  description = "Absolute path to the generated greeting file"
  value       = local_file.greeting.filename
}

# -------------------------------------------------------------
# Output with a computed value
# -------------------------------------------------------------
output "greeting_content" {
  description = "Content written to the greeting file"
  value       = local_file.greeting.content
}

# -------------------------------------------------------------
# Output reading from a data source
# -------------------------------------------------------------
output "greeting_file_size" {
  description = "Size of the greeting file read back via data source"
  value       = "${length(data.local_file.read_greeting.content)} bytes"
}

# -------------------------------------------------------------
# Sensitive output
# -------------------------------------------------------------
# Sensitive outputs are redacted in the CLI. You can still
# access them via `terraform output -raw credentials_file_path`
# or in a calling module, but they will not appear in logs.
output "credentials_file_path" {
  description = "Path to the sensitive credentials file"
  value       = local_sensitive_file.credentials.filename
  sensitive   = true
}

# -------------------------------------------------------------
# JSON output (structured data)
# -------------------------------------------------------------
# Outputting structured data is common when other tools
# (Ansible, scripts, CI pipelines) consume Terraform output.
output "config_summary" {
  description = "Summary of the generated configuration"
  value = {
    project     = var.project_name
    environment = var.environment
    version     = var.app_version
    files_created = [
      local_file.greeting.filename,
      local_file.app_config.filename,
    ]
  }
}

# -------------------------------------------------------------
# Computed output with conditional logic
# -------------------------------------------------------------
output "environment_warning" {
  description = "Warning message if deploying to production"
  value = (
    var.environment == "prod"
    ? "WARNING: You are targeting the PRODUCTION environment!"
    : "Environment: ${var.environment} (non-production)"
  )
}
