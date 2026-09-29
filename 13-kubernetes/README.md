# Kubernetes — Container Orchestration at Scale

Master Kubernetes, the industry-standard platform for deploying, scaling, and managing containerized applications in production.

## Why Kubernetes?

In enterprise environments, you need to:
- **Scale** applications across hundreds of containers
- **Self-heal** when containers fail
- **Load balance** traffic automatically
- **Roll out** updates with zero downtime
- **Manage** configuration and secrets securely
- **Schedule** workloads efficiently across clusters

Kubernetes automates all of this. It's the foundation of modern cloud-native infrastructure.

## Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Docker | 24.x+ | [docs.docker.com](https://docs.docker.com/engine/install/) |
| kubectl | 1.28+ | `curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"` |
| minikube | 1.32+ | `curl -LO https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64` |
| helm | 3.12+ | `curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \| bash` |

## Module Structure

```
13-kubernetes/
├── basics/                      # Core concepts & architecture
│   ├── 01-pods.yml              # Basic pod definition
│   ├── 02-replicasets.yml       # Replica management
│   ├── 03-namespaces.yml        # Logical isolation
│   └── architecture.md          # K8s architecture explained
│
├── deployments/                 # Application deployments
│   ├── 01-basic-deployment.yml  # Rolling update deployment
│   ├── 02-multi-container.yml   # Sidecar pattern
│   ├── 03-init-containers.yml   # Initialization logic
│   ├── 04-statefulset.yml       # Stateful applications
│   └── 05-daemonset.yml         # Node-level services
│
├── services/                    # Networking & service discovery
│   ├── 01-clusterip.yml         # Internal service
│   ├── 02-nodeport.yml          # External access via node
│   ├── 03-loadbalancer.yml      # Cloud load balancer
│   ├── 04-ingress.yml           # HTTP routing rules
│   └── 05-network-policies.yml  # Traffic control
│
├── configmaps/                  # Configuration management
│   ├── 01-env-vars.yml          # Environment variables
│   ├── 02-config-files.yml      # Configuration files
│   └── 03-dynamic-config.yml    # Runtime configuration
│
├── secrets/                     # Sensitive data management
│   ├── 01-opaque-secrets.yml    # Generic secrets
│   ├── 02-tls-secrets.yml       # TLS certificates
│   ├── 03-docker-registry.yml   # Private registry auth
│   └── 04-external-secrets.yml  # Integration with Vault
│
├── storage/                     # Persistent storage
│   ├── 01-volumes.yml           # Basic volumes
│   ├── 02-pvc.yml               # Persistent volume claims
│   ├── 03-storage-classes.yml   # Dynamic provisioning
│   └── 04-statefulset-pvc.yml   # Stateful storage
│
├── helm/                        # Package management
│   ├── 01-install-chart.sh      # Install existing charts
│   ├── 02-create-chart/         # Custom chart structure
│   ├── 03-values-override.yml   # Configuration override
│   └── 04-helm-hooks.yml        # Lifecycle hooks
│
└── operators/                   # Kubernetes operators
    ├── 01-crd.yml               # Custom resource definition
    ├── 02-controller.py         # Basic operator logic
    └── 03-prometheus-operator/  # Monitoring operator example
```

## Quick Start

### 1. Start Minikube Cluster

```bash
# Start local Kubernetes cluster
minikube start --driver=docker --cpus=4 --memory=8192

# Verify cluster is running
kubectl cluster-info
kubectl get nodes
```

### 2. Deploy Your First Application

```bash
# Create a deployment
kubectl apply -f deployments/01-basic-deployment.yml

# Check deployment status
kubectl get deployments
kubectl get pods

# Expose the deployment
kubectl apply -f services/01-clusterip.yml

# Access the application
kubectl port-forward svc/my-app 8080:80
# Visit http://localhost:8080
```

### 3. Scale the Application

```bash
# Scale to 5 replicas
kubectl scale deployment my-app --replicas=5

# Watch pods being created
kubectl get pods -w

# Check load distribution
kubectl get endpoints
```

### 4. Update with Zero Downtime

```bash
# Update image version
kubectl set image deployment/my-app app=nginx:1.21

# Watch rolling update
kubectl rollout status deployment/my-app

# Rollback if needed
kubectl rollout undo deployment/my-app
```

## Key Concepts

### Pod
The smallest deployable unit. Usually contains one container, but can have multiple (sidecar pattern).

### Deployment
Manages ReplicaSets and provides declarative updates with rollback capability.

### Service
Stable network endpoint for accessing pods. Types: ClusterIP, NodePort, LoadBalancer.

### Ingress
HTTP/HTTPS routing rules. Maps URLs to services (e.g., `/api` → api-service, `/web` → web-service).

### ConfigMap & Secret
ConfigMap: non-sensitive configuration. Secret: sensitive data (base64 encoded, encrypted at rest).

### PersistentVolume & PVC
PV: storage resource. PVC: request for storage. Decouples storage provisioning from consumption.

### StatefulSet
For stateful applications requiring stable network identities and persistent storage (databases, Kafka).

### DaemonSet
Ensures a pod runs on every node (log collectors, monitoring agents).

### Namespace
Logical cluster isolation. Separate dev/staging/prod or teams.

### Helm
Package manager for Kubernetes. Helm charts are reusable application templates.

## Essential kubectl Commands

```bash
# Cluster info
kubectl cluster-info
kubectl get nodes
kubectl get namespaces

# Workloads
kubectl get pods -A                      # All pods in all namespaces
kubectl get deployments
kubectl get statefulsets
kubectl get daemonsets

# Describe resources
kubectl describe pod <pod-name>
kubectl describe deployment <deployment-name>

# Logs
kubectl logs <pod-name>
kubectl logs -f <pod-name>               # Follow logs
kubectl logs <pod-name> -c <container>   # Multi-container pod

# Execute commands
kubectl exec -it <pod-name> -- /bin/bash
kubectl exec <pod-name> -- env

# Port forwarding
kubectl port-forward pod/<pod-name> 8080:80
kubectl port-forward svc/<service-name> 8080:80

# Apply configurations
kubectl apply -f <file.yml>
kubectl apply -f <directory>/
kubectl delete -f <file.yml>

# Scaling
kubectl scale deployment <name> --replicas=3
kubectl autoscale deployment <name> --min=2 --max=10 --cpu-percent=80

# Updates & Rollbacks
kubectl set image deployment/<name> <container>=<image>:<tag>
kubectl rollout status deployment/<name>
kubectl rollout history deployment/<name>
kubectl rollout undo deployment/<name>

# ConfigMaps & Secrets
kubectl create configmap <name> --from-file=<path>
kubectl create secret generic <name> --from-literal=key=value
kubectl get configmaps
kubectl get secrets

# Debugging
kubectl get events --sort-by='.lastTimestamp'
kubectl top nodes
kubectl top pods
kubectl describe node <node-name>
```

## Learning Path

| Step | Focus | Files |
|------|-------|-------|
| 1 | **Pods & Architecture** | `basics/01-pods.yml`, `basics/architecture.md` |
| 2 | **Deployments** | `deployments/01-basic-deployment.yml` |
| 3 | **Services & Networking** | `services/01-clusterip.yml`, `services/04-ingress.yml` |
| 4 | **Configuration** | `configmaps/01-env-vars.yml`, `secrets/01-opaque-secrets.yml` |
| 5 | **Storage** | `storage/02-pvc.yml`, `storage/03-storage-classes.yml` |
| 6 | **Stateful Apps** | `deployments/04-statefulset.yml`, `storage/04-statefulset-pvc.yml` |
| 7 | **Helm Charts** | `helm/01-install-chart.sh`, `helm/02-create-chart/` |
| 8 | **Operators** | `operators/01-crd.yml`, `operators/02-controller.py` |

## Production Patterns

### High Availability
- Run 3+ replicas across multiple nodes/zones
- Use PodDisruptionBudgets to control voluntary disruptions
- Set resource requests/limits to prevent noisy neighbors

### Security
- Run containers as non-root
- Use NetworkPolicies to restrict traffic
- Enable RBAC (Role-Based Access Control)
- Scan images for vulnerabilities
- Use Secrets instead of environment variables for sensitive data
- Encrypt secrets at rest (KMS integration)

### Observability
- Export metrics to Prometheus
- Centralize logs (Loki, ELK)
- Implement health checks (liveness, readiness, startup probes)
- Use distributed tracing (Jaeger, OpenTelemetry)

### Resource Management
- Set CPU/memory requests and limits
- Use HorizontalPodAutoscaler for dynamic scaling
- Implement ResourceQuotas per namespace
- Use LimitRanges to prevent resource exhaustion

### GitOps
- Store all K8s manifests in Git
- Use ArgoCD or Flux for continuous deployment
- Separate config from code
- Use Helm for templating

## Common Pitfalls

| Problem | Solution |
|---------|----------|
| Pod stuck in Pending | Check `kubectl describe pod` for scheduling errors, verify resource availability |
| ImagePullBackOff | Verify image name/tag, check registry credentials in Secret |
| CrashLoopBackOff | Check logs with `kubectl logs`, verify command/args, check liveness probe |
| Service not reachable | Verify selector matches pod labels, check NetworkPolicies |
| PVC stuck in Pending | Check StorageClass exists, verify PV provisioner is running |
| ConfigMap changes not reflected | Restart pods or use reloader to trigger updates |

## Integration with Other Modules

- **01-docker**: Build container images deployed on K8s
- **02-terraform**: Provision K8s clusters (EKS, GKE, AKS)
- **04-monitoring**: Prometheus Operator for K8s monitoring
- **05-devsecops**: Image scanning, admission controllers, OPA policies
- **06-networking**: Ingress controllers, service mesh
- **07-gitops**: ArgoCD for K8s GitOps
- **10/11/12-cloud**: Managed K8s services (EKS, GKE, AKS)

## Resources

- [Official Kubernetes Docs](https://kubernetes.io/docs/)
- [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)
- [Helm Documentation](https://helm.sh/docs/)
- [CNCF Landscape](https://landscape.cncf.io/)
- [Kubernetes The Hard Way](https://github.com/kelseyhightower/kubernetes-the-hard-way)

## Next Steps

After mastering K8s basics:
1. **Service Mesh** (module 17) — Istio for traffic management, observability
2. **CI/CD** (module 14) — Automate deployments to K8s
3. **Databases** (module 18) — Run stateful workloads on K8s
4. **Message Queues** (module 16) — Deploy Kafka/RabbitMQ on K8s
