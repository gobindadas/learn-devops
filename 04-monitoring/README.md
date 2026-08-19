# Module 04 -- Monitoring and Observability

## What This Module Covers

This module builds a production-grade monitoring stack from scratch. By the end,
you will understand how enterprises observe their systems and respond to incidents.

## The Three Pillars of Observability

Observability answers the question: "What is my system doing right now, and why?"

### 1. Metrics (Prometheus)
Numeric measurements collected over time. Examples: CPU usage, request count,
error rate, response latency. Metrics are cheap to store and fast to query,
making them ideal for dashboards and alerting.

### 2. Logs (Loki + Promtail)
Timestamped text records of discrete events. Examples: application errors,
access logs, audit trails. Logs provide the detail you need when metrics tell
you *something* is wrong but not *what*.

### 3. Traces (mentioned, not implemented here)
End-to-end records of a request as it flows through multiple services. Traces
show you *where* latency or errors occur in a distributed system. Tools like
Jaeger or Tempo handle this pillar.

## The Four Golden Signals (Google SRE)

Google's SRE book identifies four signals that matter most for any service:

| Signal       | What It Measures                        | Example Metric                        |
|------------- |---------------------------------------- |-------------------------------------- |
| Latency      | Time to serve a request                 | `http_request_duration_seconds`       |
| Traffic      | Demand on your system                   | `http_requests_total` (rate)          |
| Errors       | Rate of failed requests                 | `http_requests_total{status=~"5.."}` |
| Saturation   | How full your service is                | CPU %, memory %, queue depth          |

## SLIs, SLOs, and SLAs

- **SLI (Service Level Indicator):** A measured metric -- e.g., "99.2% of
  requests completed in under 300ms."
- **SLO (Service Level Objective):** A target for an SLI -- e.g., "99.9% of
  requests should complete in under 300ms over a 30-day window."
- **SLA (Service Level Agreement):** A contract with consequences -- e.g.,
  "If uptime drops below 99.95%, the customer receives a credit."

SLOs drive alerting. You alert when an SLO is at risk of being breached, not
on every transient spike.

## What You Will Build

```
+-----------+     +-----------+     +---------------+
| Your App  |---->| Prometheus|---->|   Grafana     |
| (metrics) |     | (scrape)  |     | (dashboards)  |
+-----------+     +-----------+     +---------------+
                       |
                       v
                 +-----------+     +--------+--------+
                 |Alertmanager|---->| Slack / Email / |
                 | (routing)  |    | PagerDuty       |
                 +-----------+     +-----------------+

+-----------+     +-----------+     +---------------+
| Your App  |---->| Promtail  |---->|     Loki      |
| (logs)    |     | (ship)    |     | (aggregate)   |
+-----------+     +-----------+     +---------------+
                                          |
                                          v
                                    +---------------+
                                    |   Grafana     |
                                    | (log viewer)  |
                                    +---------------+
```

## Files in This Module

| File                                      | Purpose                                    |
|------------------------------------------ |------------------------------------------- |
| `docker-compose.yml`                      | Runs the full stack locally                 |
| `prometheus/prometheus.yml`               | Prometheus scrape and service discovery     |
| `prometheus/alert-rules.yml`              | Alert rules for common failure modes        |
| `alertmanager/alertmanager.yml`           | Alert routing to Slack, email, PagerDuty   |
| `grafana/dashboards/app-dashboard.json`   | Pre-built Grafana dashboard                |
| `grafana/provisioning/dashboards.yml`     | Auto-load dashboards on startup            |
| `grafana/provisioning/datasources.yml`    | Auto-configure Prometheus and Loki sources |
| `loki/loki-config.yml`                    | Loki log aggregation configuration         |
| `promtail/promtail-config.yml`           | Promtail log shipping configuration        |

## How to Run

```bash
cd 04-monitoring
docker-compose up -d
```

Then open:
- Grafana: http://localhost:3000 (admin / admin)
- Prometheus: http://localhost:9090
- Alertmanager: http://localhost:9093

## Key Concepts to Understand

1. **Pull vs. Push:** Prometheus *pulls* metrics from targets (scraping).
   This is the opposite of tools like StatsD where apps *push* metrics.

2. **Labels:** Prometheus uses labels (key-value pairs) to add dimensions to
   metrics. `http_requests_total{method="GET", status="200"}` is a different
   time series from `http_requests_total{method="POST", status="500"}`.

3. **PromQL:** Prometheus Query Language lets you aggregate and transform
   metrics. Example: `rate(http_requests_total[5m])` gives you the per-second
   request rate averaged over 5 minutes.

4. **Alert Fatigue:** Too many alerts desensitize teams. Every alert should be
   actionable. If you get paged, you should need to *do* something. This module
   demonstrates severity-based routing to avoid waking people up for non-critical
   issues.
