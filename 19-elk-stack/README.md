# ELK Stack — Elasticsearch, Logstash, Kibana

Master the industry-standard log aggregation and search platform. Learn Elasticsearch for full-text search, Logstash for data ingestion, Kibana for visualization, and Filebeat for log shipping.

## Why ELK Stack?

When you have dozens of microservices generating gigabytes of logs daily, you need:
- **Centralized logging** — All logs in one place
- **Full-text search** — Find errors across all services in seconds
- **Real-time analysis** — Detect issues as they happen
- **Visualizations** — Dashboards for log patterns, errors, trends
- **Alerting** — Get notified on critical errors
- **Compliance** — Audit logs for security and regulatory requirements

ELK (Elastic Stack) is used by Uber, Netflix, Microsoft, and thousands of enterprises for log management at scale.

## ELK vs Loki (Module 04)

| Feature | ELK Stack | Loki (Grafana) |
|---------|-----------|----------------|
| **Indexing** | Full-text (indexes everything) | Labels only (cheaper) |
| **Query language** | Lucene / KQL | LogQL |
| **Storage cost** | High (indexes all fields) | Low (10x cheaper) |
| **Search speed** | Fast (pre-indexed) | Slower (searches raw logs) |
| **Use case** | Complex queries, compliance | Simple queries, cost-sensitive |
| **Ecosystem** | Elastic ecosystem | Grafana ecosystem |

**Rule of thumb**: Use ELK for deep log analysis and compliance. Use Loki for cost-effective monitoring.

## Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Docker | 24.x+ | [docs.docker.com](https://docs.docker.com/engine/install/) |
| Docker Compose | v2.x+ | Included with Docker Desktop |
| curl | any | Pre-installed on most Linux |
| jq | 1.6+ | `sudo dnf install jq` |

**Note**: Elasticsearch requires `vm.max_map_count=262144`. Run:
```bash
sudo sysctl -w vm.max_map_count=262144
echo "vm.max_map_count=262144" | sudo tee -a /etc/sysctl.conf
```

## Module Structure

```
19-elk-stack/
├── README.md                    # You are here
│
├── elasticsearch/               # Search & analytics engine
│   ├── docker-compose.yml       # Single-node Elasticsearch
│   ├── cluster/
│   │   └── docker-compose.yml   # 3-node cluster
│   ├── index-management/
│   │   ├── create-index.sh      # Index creation
│   │   ├── index-template.json  # Index templates
│   │   ├── ilm-policy.json      # Index lifecycle management
│   │   └── rollover.sh          # Hot-warm-cold architecture
│   ├── queries/
│   │   ├── basic-queries.sh     # Search examples
│   │   ├── aggregations.sh      # Analytics queries
│   │   └── scroll-api.sh        # Export large datasets
│   └── monitoring/
│       └── prometheus-exporter.yml # Metrics exporter
│
├── logstash/                    # Data processing pipeline
│   ├── docker-compose.yml       # Logstash standalone
│   ├── pipelines/
│   │   ├── nginx-logs.conf      # Parse Nginx logs
│   │   ├── json-logs.conf       # Parse JSON application logs
│   │   ├── syslog.conf          # Parse syslog
│   │   ├── kafka-input.conf     # Consume from Kafka
│   │   └── multi-pipeline.yml   # Multiple pipelines
│   ├── filters/
│   │   ├── grok-patterns.conf   # Custom grok patterns
│   │   ├── geoip.conf           # Geo-location enrichment
│   │   └── drop-debug.conf      # Filter out debug logs
│   └── outputs/
│       ├── elasticsearch.conf   # Output to Elasticsearch
│       └── multiple-outputs.conf # Fan-out to multiple destinations
│
├── kibana/                      # Visualization & dashboards
│   ├── docker-compose.yml       # Kibana
│   ├── dashboards/
│   │   ├── app-logs.ndjson      # Application logs dashboard
│   │   ├── nginx-access.ndjson  # Web server analytics
│   │   └── error-tracking.ndjson # Error monitoring
│   ├── alerts/
│   │   ├── error-rate.json      # Alert on high error rate
│   │   └── disk-space.json      # Alert on low disk space
│   └── saved-searches/
│       └── common-searches.ndjson # Pre-built search queries
│
├── filebeat/                    # Lightweight log shipper
│   ├── docker-compose.yml       # Filebeat
│   ├── filebeat-docker.yml      # Collect Docker container logs
│   ├── filebeat-k8s.yml         # Collect Kubernetes logs
│   ├── modules/
│   │   ├── nginx.yml            # Nginx module
│   │   ├── apache.yml           # Apache module
│   │   └── system.yml           # System logs
│   └── autodiscover/
│       └── k8s-autodiscover.yml # Auto-discover K8s pods
│
└── full-stack/                  # Complete ELK stack
    ├── docker-compose.yml       # Elasticsearch + Logstash + Kibana + Filebeat
    ├── .env                     # Environment variables
    └── setup.sh                 # Initialize stack
```

## Quick Start - Full ELK Stack

### 1. Start the Stack

```bash
cd full-stack/

# Set vm.max_map_count (required for Elasticsearch)
sudo sysctl -w vm.max_map_count=262144

# Start all services
docker-compose up -d

# Wait for services to be ready (1-2 minutes)
docker-compose logs -f

# Verify Elasticsearch
curl http://localhost:9200
curl http://localhost:9200/_cluster/health?pretty

# Access Kibana at http://localhost:5601
```

### 2. Send Sample Logs

```bash
# Install Filebeat (ships logs to Logstash/Elasticsearch)
cd filebeat/
docker-compose up -d

# Generate sample Nginx logs
for i in {1..100}; do
  curl -s http://localhost:80 > /dev/null
done

# View logs in Kibana:
# 1. Open http://localhost:5601
# 2. Menu → Discover
# 3. Create index pattern: filebeat-*
# 4. See logs in real-time
```

### 3. Search Logs

**In Kibana Discover**:
```
# Find all errors
level: "error"

# Find errors in specific service
level: "error" AND service: "api-gateway"

# Find slow requests (>1 second)
response_time: >1000

# Find 5xx errors
status: [500 TO 599]

# Combine filters
level: "error" AND service: "api-gateway" AND @timestamp: [now-1h TO now]
```

**Via API**:
```bash
# Search all indices
curl -X GET "http://localhost:9200/_search?pretty" -H 'Content-Type: application/json' -d'
{
  "query": {
    "match": {
      "level": "error"
    }
  },
  "size": 100
}
'
```

## Elasticsearch Deep Dive

### 1. Index Management

```bash
# Create index with mapping
curl -X PUT "http://localhost:9200/logs-2024" -H 'Content-Type: application/json' -d'
{
  "settings": {
    "number_of_shards": 3,
    "number_of_replicas": 1,
    "refresh_interval": "30s"
  },
  "mappings": {
    "properties": {
      "timestamp": { "type": "date" },
      "level": { "type": "keyword" },
      "message": { "type": "text" },
      "service": { "type": "keyword" },
      "response_time": { "type": "integer" }
    }
  }
}
'

# List indices
curl "http://localhost:9200/_cat/indices?v"

# Delete index
curl -X DELETE "http://localhost:9200/logs-2024"
```

### 2. Index Lifecycle Management (ILM)

**Hot-Warm-Cold Architecture**:
```json
{
  "policy": {
    "phases": {
      "hot": {
        "actions": {
          "rollover": {
            "max_size": "50GB",
            "max_age": "1d"
          }
        }
      },
      "warm": {
        "min_age": "7d",
        "actions": {
          "shrink": {
            "number_of_shards": 1
          },
          "forcemerge": {
            "max_num_segments": 1
          }
        }
      },
      "cold": {
        "min_age": "30d",
        "actions": {
          "freeze": {}
        }
      },
      "delete": {
        "min_age": "90d",
        "actions": {
          "delete": {}
        }
      }
    }
  }
}
```

**Apply ILM policy**:
```bash
curl -X PUT "http://localhost:9200/_ilm/policy/logs-policy" \
  -H 'Content-Type: application/json' \
  -d @ilm-policy.json
```

### 3. Aggregations (Analytics)

```bash
# Count logs per service
curl -X GET "http://localhost:9200/logs-*/_search?pretty" -H 'Content-Type: application/json' -d'
{
  "size": 0,
  "aggs": {
    "services": {
      "terms": {
        "field": "service.keyword",
        "size": 10
      }
    }
  }
}
'

# Average response time per service
curl -X GET "http://localhost:9200/logs-*/_search?pretty" -H 'Content-Type: application/json' -d'
{
  "size": 0,
  "aggs": {
    "services": {
      "terms": {
        "field": "service.keyword"
      },
      "aggs": {
        "avg_response_time": {
          "avg": {
            "field": "response_time"
          }
        }
      }
    }
  }
}
'

# Error rate over time (5-minute intervals)
curl -X GET "http://localhost:9200/logs-*/_search?pretty" -H 'Content-Type: application/json' -d'
{
  "size": 0,
  "aggs": {
    "errors_over_time": {
      "date_histogram": {
        "field": "@timestamp",
        "fixed_interval": "5m"
      },
      "aggs": {
        "error_count": {
          "filter": {
            "term": {
              "level": "error"
            }
          }
        }
      }
    }
  }
}
'
```

## Logstash Pipelines

### Nginx Access Logs

**nginx-logs.conf**:
```ruby
input {
  file {
    path => "/var/log/nginx/access.log"
    start_position => "beginning"
  }
}

filter {
  grok {
    match => {
      "message" => '%{IPORHOST:client_ip} - - \[%{HTTPDATE:timestamp}\] "%{WORD:method} %{URIPATHPARAM:request} HTTP/%{NUMBER:http_version}" %{NUMBER:status} %{NUMBER:bytes} "%{DATA:referrer}" "%{DATA:user_agent}"'
    }
  }
  
  date {
    match => [ "timestamp", "dd/MMM/yyyy:HH:mm:ss Z" ]
    target => "@timestamp"
  }
  
  geoip {
    source => "client_ip"
    target => "geoip"
  }
  
  mutate {
    convert => {
      "status" => "integer"
      "bytes" => "integer"
    }
  }
}

output {
  elasticsearch {
    hosts => ["http://elasticsearch:9200"]
    index => "nginx-access-%{+YYYY.MM.dd}"
  }
  
  # Also output to stdout for debugging
  stdout {
    codec => rubydebug
  }
}
```

### JSON Application Logs

**json-logs.conf**:
```ruby
input {
  tcp {
    port => 5000
    codec => json
  }
}

filter {
  # Drop debug logs in production
  if [level] == "debug" {
    drop {}
  }
  
  # Add tags for critical errors
  if [level] == "error" and [status] >= 500 {
    mutate {
      add_tag => ["critical"]
    }
  }
  
  # Parse exception stack traces
  if [exception] {
    ruby {
      code => "event.set('exception_class', event.get('exception').split(':')[0])"
    }
  }
}

output {
  elasticsearch {
    hosts => ["http://elasticsearch:9200"]
    index => "app-logs-%{+YYYY.MM.dd}"
  }
}
```

## Kibana Dashboards

### Create Dashboard

1. **Index Pattern**: Menu → Stack Management → Index Patterns → Create
   - Pattern: `app-logs-*`
   - Time field: `@timestamp`

2. **Visualizations**:
   - **Error count over time**: Line chart, Y-axis: Count, X-axis: @timestamp
   - **Top errors**: Data table, Rows: message.keyword (filtered by level:error)
   - **Response time percentiles**: Metric, P50/P95/P99 of response_time
   - **Service health**: Pie chart, Slice by service, Color by error rate

3. **Alerts**:
   ```json
   {
     "name": "High Error Rate",
     "schedule": { "interval": "5m" },
     "conditions": [{
       "query": "level:error",
       "threshold": 100,
       "timeWindow": "5m"
     }],
     "actions": [{
       "type": "email",
       "to": "oncall@example.com",
       "subject": "High error rate detected"
     }]
   }
   ```

## Filebeat Configuration

**filebeat.yml**:
```yaml
filebeat.inputs:
- type: log
  enabled: true
  paths:
    - /var/log/nginx/access.log
    - /var/log/nginx/error.log
  fields:
    log_type: nginx
  fields_under_root: true

- type: docker
  containers.ids:
    - '*'
  processors:
    - add_docker_metadata: ~

# Output to Logstash
output.logstash:
  hosts: ["logstash:5044"]
  
# OR output directly to Elasticsearch
output.elasticsearch:
  hosts: ["http://elasticsearch:9200"]
  indices:
    - index: "nginx-%{+yyyy.MM.dd}"
      when.equals:
        log_type: "nginx"
    - index: "app-%{+yyyy.MM.dd}"
      when.equals:
        log_type: "app"

# Kibana dashboards
setup.kibana:
  host: "kibana:5601"

# Enable modules
filebeat.modules:
- module: nginx
  access:
    enabled: true
    var.paths: ["/var/log/nginx/access.log"]
  error:
    enabled: true
    var.paths: ["/var/log/nginx/error.log"]
```

## Best Practices

### Performance
- **Bulk indexing**: Batch documents (5-15 MB per bulk request)
- **Refresh interval**: Set to 30s (default 1s is too frequent)
- **Shard sizing**: 20-50 GB per shard (too many small shards hurt performance)
- **Replica count**: 1 replica for HA, 2+ for read-heavy workloads

### Storage Optimization
- **ILM**: Hot-warm-cold architecture saves 50-70% storage
- **Compression**: Enable best_compression for warm/cold indices
- **Source exclusion**: Exclude `_source` if you don't need original documents
- **Index rollover**: Daily indices for logs (easier to delete old data)

### Security
- **TLS**: Enable TLS for Elasticsearch HTTP API
- **Authentication**: Use Elasticsearch security (basic auth, API keys)
- **RBAC**: Least privilege access per user/app
- **Network isolation**: Run Elasticsearch on private network

### Reliability
- **Cluster**: 3+ master-eligible nodes (avoid split-brain)
- **Replicas**: 1 replica per index (survive 1 node failure)
- **Monitoring**: Track cluster health, JVM heap, disk usage
- **Backups**: Snapshot to S3/GCS daily

## Common Pitfalls

| Problem | Solution |
|---------|----------|
| Cluster red/yellow | Check `_cat/shards`, allocate unassigned shards |
| High JVM heap usage | Increase heap (50% of RAM, max 32 GB) |
| Slow queries | Add filters before full-text search, use `_source` filtering |
| Circuit breaker errors | Reduce query complexity or increase breaker limit |
| Disk full | Enable ILM, delete old indices, expand disk |

## Integration with Other Modules

- **01-docker**: Run ELK stack in containers
- **04-monitoring**: Compare with Loki (module 04)
- **13-kubernetes**: Deploy ELK on K8s with ECK operator
- **14-cicd**: Ship CI/CD logs to Elasticsearch
- **15-kafka**: Logstash consumes from Kafka

## Resources

- [Elasticsearch Guide](https://www.elastic.co/guide/en/elasticsearch/reference/current/index.html)
- [Logstash Reference](https://www.elastic.co/guide/en/logstash/current/index.html)
- [Kibana Guide](https://www.elastic.co/guide/en/kibana/current/index.html)
- [Filebeat Reference](https://www.elastic.co/guide/en/beats/filebeat/current/index.html)
- [Grok Debugger](https://grokdebugger.com/)

## Next Steps

After mastering ELK:
1. **Elastic Cloud on Kubernetes (ECK)** — Deploy on K8s
2. **APM (Application Performance Monitoring)** — Trace distributed transactions
3. **Machine Learning** — Anomaly detection on logs
4. **Elastic Security** — SIEM for threat detection
