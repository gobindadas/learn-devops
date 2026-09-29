# =============================================================================
# OPA Policy: Require Labels on Kubernetes Resources
# =============================================================================
#
# This policy enforces that all Kubernetes resources carry a minimum set of
# labels. Labels are key-value pairs attached to objects for identification,
# organization, and operational management.
#
# REQUIRED LABELS:
#   app           - The application name (e.g., "payment-service")
#   team          - The owning team (e.g., "platform", "payments")
#   environment   - The deployment environment (e.g., "dev", "staging", "prod")
#   cost-center   - The cost center for billing/chargeback (e.g., "eng-1234")
#
# WHY REQUIRE LABELS?
#   - Ownership: When an alert fires at 2 AM, labels tell oncall who owns the
#     service and where to escalate.
#   - Cost allocation: Cloud costs can be attributed to teams via labels,
#     enabling chargeback and showback models.
#   - Operational queries: "Show me all production pods owned by the payments
#     team" is only possible if labels exist consistently.
#   - Policy enforcement: NetworkPolicies, PodSecurityPolicies, and RBAC can
#     target resources by label.
#   - Monitoring and alerting: Prometheus scraping, Grafana dashboards, and
#     alert routing all depend on consistent labels.
#
# DEPLOYMENT:
#   # Test locally with conftest:
#   conftest test deployment.yaml --policy require-labels.rego
#
#   # Enforce in-cluster with OPA Gatekeeper:
#   # Create a ConstraintTemplate and Constraint referencing this policy.
#
# =============================================================================

package kubernetes.admission

# Define the set of labels that must be present on every resource.
# Add or remove labels here to match your organization's requirements.
required_labels := {
    "app",
    "team",
    "environment",
    "cost-center",
}

# Allowed values for the "environment" label. This prevents typos and
# inconsistencies like "production" vs "prod" vs "PROD".
allowed_environments := {
    "dev",
    "staging",
    "prod",
}

# -----------------------------------------------------------------------------
# Rule: Require all mandatory labels
# -----------------------------------------------------------------------------
# This rule checks that every required label exists in the resource's metadata.
# It generates one violation message per missing label, so the user sees all
# missing labels at once rather than fixing them one at a time.

violation[{"msg": msg}] {
    required_label := required_labels[_]
    not has_label(input.review.object.metadata.labels, required_label)
    msg := sprintf(
        "%s '%s' in namespace '%s' is missing required label '%s'. "
        + "All resources must have the following labels: %s.",
        [input.review.object.kind,
         input.review.object.metadata.name,
         input.review.object.metadata.namespace,
         required_label,
         concat(", ", required_labels)]
    )
}

# Helper function to check if a label key exists. Using a helper avoids
# a runtime error when metadata.labels is not set at all (which is valid
# in Kubernetes -- labels are optional by default).
has_label(labels, key) {
    _ = labels[key]
}

# -----------------------------------------------------------------------------
# Rule: Validate environment label value
# -----------------------------------------------------------------------------
# Even when the "environment" label is present, its value must be from the
# allowed set. This prevents drift caused by inconsistent naming.

violation[{"msg": msg}] {
    env_value := input.review.object.metadata.labels["environment"]
    not allowed_environments[env_value]
    msg := sprintf(
        "%s '%s' has invalid environment label value '%s'. "
        + "Allowed values are: %s.",
        [input.review.object.kind,
         input.review.object.metadata.name,
         env_value,
         concat(", ", allowed_environments)]
    )
}

# -----------------------------------------------------------------------------
# Rule: Require labels on pod template specs
# -----------------------------------------------------------------------------
# Controllers like Deployments, StatefulSets, and DaemonSets contain a pod
# template. The pods created from that template should also carry the required
# labels, because monitoring and network policies often select pods by label.
#
# Without this rule, a Deployment could have correct labels on the Deployment
# object itself but create pods without any labels.

violation[{"msg": msg}] {
    # Only apply to resource kinds that have a pod template
    pod_template_kinds := {"Deployment", "StatefulSet", "DaemonSet", "Job", "CronJob"}
    pod_template_kinds[input.review.object.kind]

    required_label := required_labels[_]
    template_labels := input.review.object.spec.template.metadata.labels
    not has_label(template_labels, required_label)
    msg := sprintf(
        "%s '%s' pod template is missing required label '%s'. "
        + "Labels on the pod template are used for service discovery, "
        + "network policies, and monitoring. Add the label to "
        + "spec.template.metadata.labels.",
        [input.review.object.kind,
         input.review.object.metadata.name,
         required_label]
    )
}

# -----------------------------------------------------------------------------
# Rule: Label values must not be empty
# -----------------------------------------------------------------------------
# A label that exists but has an empty value provides no useful information.
# This catches cases like: labels: { app: "" }

violation[{"msg": msg}] {
    required_label := required_labels[_]
    value := input.review.object.metadata.labels[required_label]
    value == ""
    msg := sprintf(
        "%s '%s' has required label '%s' but its value is empty. "
        + "Provide a meaningful value.",
        [input.review.object.kind,
         input.review.object.metadata.name,
         required_label]
    )
}
