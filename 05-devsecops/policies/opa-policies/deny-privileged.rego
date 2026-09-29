# =============================================================================
# OPA Policy: Deny Privileged Containers
# =============================================================================
#
# This policy prevents Kubernetes workloads from running with elevated
# privileges that could compromise the host system. It enforces the principle
# of least privilege by denying:
#
#   1. Privileged containers (full host access, equivalent to root on the node)
#   2. hostNetwork (access to the node's network namespace)
#   3. hostPID (visibility into all processes on the node)
#   4. hostIPC (access to the node's inter-process communication)
#
# WHY THIS MATTERS:
#   A privileged container can escape its isolation boundary and access the
#   host's filesystem, network, and processes. A single compromised privileged
#   container can lead to full cluster compromise.
#
# HOW IT WORKS:
#   Open Policy Agent (OPA) evaluates this policy against Kubernetes admission
#   requests. When a user tries to create or update a Pod (or a controller that
#   creates Pods), OPA checks the spec against these rules and returns a denial
#   if any violation is found.
#
# DEPLOYMENT:
#   This policy can be enforced using:
#   - OPA Gatekeeper (Kubernetes-native OPA integration)
#   - Kyverno (alternative policy engine with a simpler syntax)
#   - Conftest (CLI tool for testing configs in CI pipelines):
#       conftest test deployment.yaml -p deny-privileged.rego
#
# TESTING:
#   # Test with conftest:
#   conftest test my-deployment.yaml --policy deny-privileged.rego
#
#   # Test with opa eval:
#   opa eval --data deny-privileged.rego --input pod.json "data.kubernetes.admission.violation"
#
# =============================================================================

package kubernetes.admission

# "violation" is the conventional rule name for Gatekeeper ConstraintTemplate
# policies. Each violation produces a structured result with a message explaining
# what failed and why.

# -----------------------------------------------------------------------------
# Rule 1: Deny privileged containers
# -----------------------------------------------------------------------------
# securityContext.privileged = true gives the container almost all capabilities
# of the host. This is rarely needed -- even debuggers and system tools can
# usually run with specific capabilities instead.
#
# Applies to both regular containers and init containers. Init containers run
# before the main containers start and have the same security implications.

violation[{"msg": msg}] {
    container := input.review.object.spec.containers[_]
    container.securityContext.privileged == true
    msg := sprintf(
        "Container '%s' in %s '%s' is running in privileged mode. "
        + "Remove 'securityContext.privileged: true' or set it to false. "
        + "If elevated capabilities are needed, use 'securityContext.capabilities.add' "
        + "to grant only the specific capabilities required.",
        [container.name,
         input.review.object.kind,
         input.review.object.metadata.name]
    )
}

violation[{"msg": msg}] {
    container := input.review.object.spec.initContainers[_]
    container.securityContext.privileged == true
    msg := sprintf(
        "Init container '%s' in %s '%s' is running in privileged mode. "
        + "Init containers have the same security implications as regular containers.",
        [container.name,
         input.review.object.kind,
         input.review.object.metadata.name]
    )
}

# Also check ephemeral containers (used for kubectl debug sessions).
violation[{"msg": msg}] {
    container := input.review.object.spec.ephemeralContainers[_]
    container.securityContext.privileged == true
    msg := sprintf(
        "Ephemeral container '%s' in %s '%s' is running in privileged mode.",
        [container.name,
         input.review.object.kind,
         input.review.object.metadata.name]
    )
}

# -----------------------------------------------------------------------------
# Rule 2: Deny hostNetwork
# -----------------------------------------------------------------------------
# hostNetwork: true places the Pod in the node's network namespace. The Pod
# can see all network traffic on the node, bind to any port, and bypass
# NetworkPolicies entirely.
#
# Legitimate use cases are very rare -- only certain CNI plugins and node-level
# monitoring agents need this.

violation[{"msg": msg}] {
    input.review.object.spec.hostNetwork == true
    msg := sprintf(
        "%s '%s' has hostNetwork enabled. This gives the pod full access to "
        + "the node's network stack, bypassing NetworkPolicies. "
        + "Use a Service or Ingress instead.",
        [input.review.object.kind,
         input.review.object.metadata.name]
    )
}

# -----------------------------------------------------------------------------
# Rule 3: Deny hostPID
# -----------------------------------------------------------------------------
# hostPID: true lets the Pod see all processes running on the node, including
# processes in other Pods. This enables:
#   - Reading environment variables of other processes (which may contain secrets)
#   - Sending signals (SIGKILL) to other processes
#   - Accessing /proc filesystem of all processes

violation[{"msg": msg}] {
    input.review.object.spec.hostPID == true
    msg := sprintf(
        "%s '%s' has hostPID enabled. This exposes all host processes to the "
        + "pod, allowing it to read environment variables and send signals to "
        + "any process on the node.",
        [input.review.object.kind,
         input.review.object.metadata.name]
    )
}

# -----------------------------------------------------------------------------
# Rule 4: Deny hostIPC
# -----------------------------------------------------------------------------
# hostIPC: true shares the node's IPC namespace (shared memory segments,
# semaphores, message queues) with the Pod. This can be used to read data
# from or interfere with other processes on the node.

violation[{"msg": msg}] {
    input.review.object.spec.hostIPC == true
    msg := sprintf(
        "%s '%s' has hostIPC enabled. This shares the node's IPC namespace, "
        + "allowing the pod to access shared memory of other processes on the node.",
        [input.review.object.kind,
         input.review.object.metadata.name]
    )
}
