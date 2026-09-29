# Service Mesh — Traffic Management for Microservices

Master Istio and Linkerd for managing, securing, and observing microservices communication. Learn how service meshes solve the hardest problems in distributed systems.

## Why Service Mesh?

When you have dozens or hundreds of microservices, you need:
- **Encrypted traffic** between services (mTLS)
- **Traffic routing** (canary, blue/green, A/B testing)
- **Load balancing** with automatic retries and circuit breaking
- **Observability** (metrics, traces, logs) without code changes
- **Rate limiting** and quota enforcement
- **Failure injection** for chaos engineering
- **Access control** (who can call what)

Service meshes provide all of this transparently via sidecar proxies. No code changes required.

## Istio vs Linkerd

| Feature | Istio | Linkerd |
|---------|-------|---------|
| **Complexity** | High (powerful but complex) | Low (simple, opinionated) |
| **Resource usage** | Medium-High | Low |
| **mTLS** | Yes | Yes (automatic) |
| **Traffic management** | Extensive | Basic |
| **Observability** | Prometheus, Jaeger, Kiali | Prometheus, Grafana |
| **Multi-cluster** | Yes | Yes |
| **Extensions** | WebAssembly plugins | Limited |
| **Learning curve** | Steep | Gentle |

**Rule of thumb**: Start with Linkerd for simplicity. Use Istio when you need advanced traffic management or multi-tenancy.

## Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Kubernetes | 1.28+ | minikube, kind, or cloud K8s |
| kubectl | 1.28+ | [kubernetes.io/docs/tasks/tools](https://kubernetes.io/docs/tasks/tools/) |
| istioctl | 1.20+ | `curl -L https://istio.io/downloadIstio \| sh -` |
| linkerd CLI | 2.14+ | `curl -sL https://run.linkerd.io/install \| sh` |
| Helm | 3.12+ | `curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \| bash` |

## Module Structure

```
17-service-mesh/
├── README.md                    # You are here
│
├── istio/                       # Istio service mesh
│   ├── install/
│   │   ├── install.sh           # Install Istio with istioctl
│   │   └── profiles/            # Installation profiles
│   ├── traffic-management/
│   │   ├── virtual-service.yml  # Traffic routing
│   │   ├── destination-rule.yml # Load balancing, circuit breaking
│   │   ├── gateway.yml          # Ingress/egress
│   │   ├── canary-deployment.yml # Canary rollout
│   │   └── traffic-mirroring.yml # Shadow traffic
│   ├── security/
│   │   ├── mtls.yml             # Mutual TLS
│   │   ├── authorization.yml    # Access control policies
│   │   └── jwt-auth.yml         # JWT authentication
│   ├── observability/
│   │   ├── prometheus.yml       # Metrics collection
│   │   ├── jaeger.yml           # Distributed tracing
│   │   ├── kiali.yml            # Service mesh visualization
│   │   └── grafana-dashboards/  # Pre-built dashboards
│   ├── resilience/
│   │   ├── timeout.yml          # Request timeouts
│   │   ├── retry.yml            # Automatic retries
│   │   ├── circuit-breaker.yml  # Circuit breaker pattern
│   │   └── fault-injection.yml  # Chaos testing
│   └── multi-cluster/
│       └── multi-primary.yml    # Multi-cluster setup
│
└── linkerd/                     # Linkerd service mesh
    ├── install/
    │   ├── install.sh           # Install Linkerd
    │   └── check.sh             # Pre-installation checks
    ├── traffic-management/
    │   ├── traffic-split.yml    # Canary deployments
    │   └── service-profile.yml  # Per-route metrics
    ├── security/
    │   ├── mtls-auto.yml        # Automatic mTLS
    │   └── authorization.yml    # Server authorization
    ├── observability/
    │   ├── dashboard.sh         # Linkerd dashboard
    │   ├── tap.sh               # Live request tap
    │   └── metrics.yml          # Prometheus integration
    └── multi-cluster/
        └── multi-cluster.yml    # Multi-cluster setup
```

## Quick Start - Istio

### 1. Install Istio

```bash
cd istio/install/

# Download Istio
curl -L https://istio.io/downloadIstio | sh -
cd istio-*
export PATH=$PWD/bin:$PATH

# Pre-installation check
istioctl x precheck

# Install with demo profile (includes Grafana, Jaeger, Kiali)
istioctl install --set profile=demo -y

# Enable sidecar injection for default namespace
kubectl label namespace default istio-injection=enabled

# Verify installation
istioctl verify-install
kubectl get pods -n istio-system
```

### 2. Deploy Sample App with Istio

```bash
# Deploy Bookinfo sample app
kubectl apply -f samples/bookinfo/platform/kube/bookinfo.yaml

# Wait for pods to be ready
kubectl get pods

# Each pod now has 2 containers: app + istio-proxy (sidecar)
kubectl get pod <pod-name> -o jsonpath='{.spec.containers[*].name}'

# Create Istio Gateway (ingress)
kubectl apply -f samples/bookinfo/networking/bookinfo-gateway.yaml

# Get ingress URL
export INGRESS_HOST=$(kubectl get svc istio-ingressgateway -n istio-system -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
export GATEWAY_URL=$INGRESS_HOST:80

# Test the app
curl http://$GATEWAY_URL/productpage
```

### 3. Traffic Management - Canary Deployment

```yaml
# virtual-service-canary.yml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews
spec:
  hosts:
    - reviews
  http:
  - match:
    - headers:
        user:
          exact: tester
    route:
    - destination:
        host: reviews
        subset: v2
  - route:
    - destination:
        host: reviews
        subset: v1
      weight: 90
    - destination:
        host: reviews
        subset: v2
      weight: 10

---
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: reviews
spec:
  host: reviews
  subsets:
  - name: v1
    labels:
      version: v1
  - name: v2
    labels:
      version: v2
```

Apply:
```bash
kubectl apply -f virtual-service-canary.yml

# 90% traffic → v1, 10% → v2 (canary)
# User 'tester' → always v2 (for testing)
```

### 4. Observability - Kiali Dashboard

```bash
# Open Kiali (service mesh visualization)
istioctl dashboard kiali

# Open Grafana (metrics)
istioctl dashboard grafana

# Open Jaeger (distributed tracing)
istioctl dashboard jaeger

# Generate traffic
for i in {1..100}; do curl -s http://$GATEWAY_URL/productpage > /dev/null; done

# View in Kiali: Graph → Default namespace → Versioned app graph
```

### 5. Security - Mutual TLS

```yaml
# mtls-strict.yml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: default
spec:
  mtls:
    mode: STRICT  # Require mTLS for all services
```

Apply:
```bash
kubectl apply -f mtls-strict.yml

# All service-to-service traffic now encrypted with mTLS
# Check mTLS status
istioctl authn tls-check <pod-name> <service-name>
```

### 6. Resilience - Circuit Breaker

```yaml
# circuit-breaker.yml
apiVersion: networking.istio.io/v1beta1
kind: DestinationRule
metadata:
  name: reviews
spec:
  host: reviews
  trafficPolicy:
    connectionPool:
      tcp:
        maxConnections: 10
      http:
        http1MaxPendingRequests: 10
        maxRequestsPerConnection: 2
    outlierDetection:
      consecutive5xxErrors: 5
      interval: 30s
      baseEjectionTime: 30s
      maxEjectionPercent: 50
```

Apply:
```bash
kubectl apply -f circuit-breaker.yml

# If 5 consecutive errors occur, pod is ejected for 30s
```

## Quick Start - Linkerd

### 1. Install Linkerd

```bash
cd linkerd/install/

# Download Linkerd CLI
curl -sL https://run.linkerd.io/install | sh
export PATH=$HOME/.linkerd2/bin:$PATH

# Pre-installation check
linkerd check --pre

# Install Linkerd control plane
linkerd install --crds | kubectl apply -f -
linkerd install | kubectl apply -f -

# Verify installation
linkerd check
```

### 2. Inject Linkerd Proxy

```bash
# Option 1: Auto-inject (annotation on namespace)
kubectl annotate namespace default linkerd.io/inject=enabled

# Option 2: Manual inject
kubectl get deploy -o yaml | linkerd inject - | kubectl apply -f -

# Verify pods have Linkerd sidecar
linkerd -n default check --proxy
```

### 3. Traffic Management - Canary with Traffic Split

```yaml
# traffic-split.yml
apiVersion: split.smi-spec.io/v1alpha2
kind: TrafficSplit
metadata:
  name: reviews-split
spec:
  service: reviews
  backends:
  - service: reviews-v1
    weight: 900  # 90%
  - service: reviews-v2
    weight: 100  # 10%
```

Apply:
```bash
kubectl apply -f traffic-split.yml
```

### 4. Observability - Linkerd Dashboard

```bash
# Install Linkerd Viz extension (observability)
linkerd viz install | kubectl apply -f -
linkerd viz check

# Open dashboard
linkerd viz dashboard

# Live traffic tap (see requests in real-time)
linkerd viz tap deploy/reviews

# Top routes by traffic
linkerd viz top deploy/reviews

# View service profile
linkerd viz routes deploy/reviews
```

### 5. Security - Automatic mTLS

```bash
# Linkerd automatically enables mTLS between meshed pods
# Check mTLS status
linkerd viz edges deployment -n default

# See mTLS traffic in dashboard (green locks)
linkerd viz dashboard
```

## Service Mesh Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Kubernetes Cluster                         │
│                                                              │
│  ┌──────────────────┐      ┌──────────────────┐            │
│  │   Service A      │      │   Service B      │            │
│  │  ┌────────────┐  │      │  ┌────────────┐  │            │
│  │  │ App        │  │      │  │ App        │  │            │
│  │  │ Container  │  │      │  │ Container  │  │            │
│  │  └────────────┘  │      │  └────────────┘  │            │
│  │  ┌────────────┐  │      │  ┌────────────┐  │            │
│  │  │ Istio      │◄─┼──────┼─►│ Istio      │  │            │
│  │  │ Envoy      │  │ mTLS │  │ Envoy      │  │            │
│  │  │ Proxy      │  │      │  │ Proxy      │  │            │
│  │  └────────────┘  │      │  └────────────┘  │            │
│  └────────┬─────────┘      └────────┬─────────┘            │
│           │                         │                       │
│           └─────────┬───────────────┘                       │
│                     │                                       │
│          ┌──────────▼──────────┐                           │
│          │  Istio Control Plane│                           │
│          │  - Pilot (config)   │                           │
│          │  - Citadel (certs)  │                           │
│          │  - Galley (validation) │                        │
│          └─────────────────────┘                           │
│                     │                                       │
│          ┌──────────▼──────────┐                           │
│          │   Observability     │                           │
│          │  - Prometheus       │                           │
│          │  - Jaeger           │                           │
│          │  - Kiali            │                           │
│          └─────────────────────┘                           │
└─────────────────────────────────────────────────────────────┘
```

## Use Cases

### 1. Zero-Trust Networking
Encrypt all service-to-service traffic with mTLS. Enforce authentication and authorization policies.

### 2. Canary Deployments
Gradually shift traffic from v1 to v2. Roll back instantly if errors increase.

### 3. Multi-Cluster Communication
Connect services across Kubernetes clusters (on-prem + cloud, multi-region).

### 4. Observability Without Code Changes
Get metrics, traces, and logs automatically via sidecar proxies.

### 5. Chaos Engineering
Inject faults (delays, errors) to test resilience.

```yaml
# fault-injection.yml
apiVersion: networking.istio.io/v1beta1
kind: VirtualService
metadata:
  name: reviews-fault
spec:
  hosts:
  - reviews
  http:
  - fault:
      delay:
        percentage:
          value: 10
        fixedDelay: 5s
      abort:
        percentage:
          value: 5
        httpStatus: 500
    route:
    - destination:
        host: reviews
```

## Best Practices

### Performance
- **Resource limits**: Set CPU/memory limits on sidecars
- **Connection pooling**: Configure connection pools to avoid overhead
- **Locality-aware load balancing**: Route to pods in same zone

### Security
- **mTLS everywhere**: Require STRICT mode in production
- **Least privilege**: Use AuthorizationPolicies to restrict access
- **Rotate certificates**: Use short-lived certs (default 24h)

### Observability
- **Export metrics**: Send Prometheus metrics to central store
- **Distributed tracing**: Sample 1-10% of requests (high traffic)
- **Service-level objectives**: Define SLOs, alert on violations

### Operations
- **Gradual rollout**: Mesh a few services first, then expand
- **Canary Istio upgrades**: Test new Istio version on staging first
- **Monitor resource usage**: Sidecars add 50-200MB RAM per pod

## Common Pitfalls

| Problem | Solution |
|---------|----------|
| High latency | Reduce sidecar resource requests, enable protocol detection |
| Sidecar crashes | Check resource limits, review error logs |
| mTLS errors | Verify certificates, check PeerAuthentication policies |
| Traffic not routed | Check VirtualService/DestinationRule, verify selectors |
| Dashboard not accessible | Check ingress/gateway configuration |

## Integration with Other Modules

- **13-kubernetes**: Service mesh runs on K8s
- **04-monitoring**: Export metrics to Prometheus
- **05-devsecops**: mTLS, authorization policies
- **14-cicd**: Automate canary deployments

## Resources

- [Istio Documentation](https://istio.io/latest/docs/)
- [Linkerd Documentation](https://linkerd.io/docs/)
- [Service Mesh Comparison](https://servicemesh.es/)
- [Istio Best Practices](https://istio.io/latest/docs/ops/best-practices/)

## Next Steps

After mastering service mesh:
1. **Multi-cluster** — Connect services across clusters
2. **WebAssembly** — Extend Istio with Wasm plugins
3. **GitOps** — Automate mesh config with ArgoCD
