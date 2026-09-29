# Apache Kafka — Distributed Event Streaming Platform

Master Kafka, the industry-standard platform for building real-time data pipelines and streaming applications. Essential for event-driven architectures, microservices communication, and high-throughput data processing.

## Why Kafka?

In modern distributed systems, you need to:
- **Process billions of events per day** with low latency
- **Decouple** producers from consumers
- **Replay events** for recovery or new consumers
- **Scale horizontally** to handle traffic spikes
- **Guarantee message ordering** within partitions
- **Persist data** for configurable retention periods

Kafka solves all of this. It's used by 80% of Fortune 100 companies for critical data infrastructure.

## Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Docker | 24.x+ | [docs.docker.com](https://docs.docker.com/engine/install/) |
| Docker Compose | v2.x+ | Included with Docker Desktop |
| Java | 11+ | `sudo dnf install java-11-openjdk` |
| Python | 3.8+ | `sudo dnf install python3` (for clients) |

## Module Structure

```
15-kafka/
├── README.md                    # You are here
│
├── basics/                      # Core concepts
│   ├── docker-compose.yml       # Kafka + Zookeeper cluster
│   ├── kraft-docker-compose.yml # Kafka without Zookeeper (KRaft mode)
│   ├── create-topics.sh         # Topic management
│   ├── produce-consume.sh       # Basic producer/consumer
│   └── architecture.md          # Kafka architecture explained
│
├── producers/                   # Producer patterns
│   ├── simple-producer.py       # Basic producer
│   ├── idempotent-producer.py   # Exactly-once producer
│   ├── batch-producer.py        # High-throughput batching
│   ├── partitioner.py           # Custom partitioning logic
│   └── async-producer.py        # Async callbacks
│
├── consumers/                   # Consumer patterns
│   ├── simple-consumer.py       # Basic consumer
│   ├── consumer-group.py        # Parallel consumption
│   ├── manual-commit.py         # At-least-once semantics
│   ├── exactly-once.py          # Exactly-once semantics
│   └── rebalance-listener.py    # Handle partition rebalancing
│
├── streams/                     # Kafka Streams
│   ├── word-count.py            # Classic stream processing
│   ├── aggregation.py           # Windowed aggregations
│   ├── join.py                  # Stream-stream joins
│   └── stateful-processing.py   # State stores
│
├── connect/                     # Kafka Connect
│   ├── jdbc-source.json         # Database → Kafka
│   ├── jdbc-sink.json           # Kafka → Database
│   ├── s3-sink.json             # Kafka → S3
│   └── custom-connector/        # Build custom connector
│
└── schema-registry/             # Schema management
    ├── docker-compose.yml       # Schema Registry setup
    ├── avro-producer.py         # Avro serialization
    ├── avro-consumer.py         # Avro deserialization
    └── schemas/                 # Avro schemas
```

## Quick Start

### 1. Start Kafka Cluster

```bash
cd basics/

# Option 1: Kafka with Zookeeper (traditional)
docker-compose up -d

# Option 2: Kafka with KRaft (Zookeeper-less, modern)
docker-compose -f kraft-docker-compose.yml up -d

# Verify cluster is running
docker-compose ps
```

### 2. Create a Topic

```bash
# Create topic with 3 partitions, replication factor 1
docker exec kafka kafka-topics.sh \
  --create \
  --topic orders \
  --bootstrap-server localhost:9092 \
  --partitions 3 \
  --replication-factor 1

# List topics
docker exec kafka kafka-topics.sh \
  --list \
  --bootstrap-server localhost:9092

# Describe topic
docker exec kafka kafka-topics.sh \
  --describe \
  --topic orders \
  --bootstrap-server localhost:9092
```

### 3. Produce Messages

```bash
# Console producer
docker exec -it kafka kafka-console-producer.sh \
  --topic orders \
  --bootstrap-server localhost:9092

# Type messages (one per line):
# {"order_id": 1, "customer": "Alice", "amount": 99.99}
# {"order_id": 2, "customer": "Bob", "amount": 149.99}
# Press Ctrl+C to exit
```

### 4. Consume Messages

```bash
# Console consumer (from beginning)
docker exec kafka kafka-console-consumer.sh \
  --topic orders \
  --from-beginning \
  --bootstrap-server localhost:9092

# Consumer with consumer group
docker exec kafka kafka-console-consumer.sh \
  --topic orders \
  --group order-processors \
  --bootstrap-server localhost:9092
```

### 5. Run Python Producer/Consumer

```bash
# Install Kafka Python client
pip3 install kafka-python

# Run simple producer
cd producers/
python3 simple-producer.py

# Run simple consumer (in another terminal)
cd consumers/
python3 simple-consumer.py
```

## Core Concepts

### Topic
A category or feed name to which records are published. Similar to a table in a database.

### Partition
Topics are split into partitions for parallelism. Each partition is an ordered, immutable sequence of records.

### Offset
Each record in a partition has a unique sequential ID called an offset. Consumers track their position.

### Producer
Publishes records to topics. Chooses which partition to send to (round-robin or custom partitioner).

### Consumer
Reads records from topics. Part of a consumer group for parallel processing.

### Consumer Group
Multiple consumers sharing the work of consuming a topic. Each partition is assigned to one consumer in the group.

### Broker
A Kafka server. Cluster consists of multiple brokers for fault tolerance and scalability.

### Replication Factor
Number of copies of each partition. RF=3 means data survives 2 broker failures.

### Leader & Follower
Each partition has one leader (handles reads/writes) and multiple followers (replicate data).

### Zookeeper / KRaft
Zookeeper: coordination service (legacy). KRaft: Kafka's native consensus protocol (modern, no Zookeeper needed).

## Kafka Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    Kafka Cluster                         │
│                                                          │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐     │
│  │  Broker 1   │  │  Broker 2   │  │  Broker 3   │     │
│  │             │  │             │  │             │     │
│  │  Topic A    │  │  Topic A    │  │  Topic A    │     │
│  │  P0 (L)     │  │  P0 (F)     │  │  P1 (L)     │     │
│  │  P1 (F)     │  │  P1 (F)     │  │  P2 (L)     │     │
│  │  P2 (F)     │  │  P2 (F)     │  │  P0 (F)     │     │
│  └─────────────┘  └─────────────┘  └─────────────┘     │
│                                                          │
└─────────────────────────────────────────────────────────┘
         ▲                                    │
         │                                    │
  ┌──────┴────────┐                  ┌────────▼────────┐
  │   Producers   │                  │    Consumers    │
  │               │                  │  (Group: app1)  │
  │  - Web API    │                  │                 │
  │  - IoT devices│                  │  - Consumer 1   │
  │  - DB changes │                  │  - Consumer 2   │
  └───────────────┘                  │  - Consumer 3   │
                                     └─────────────────┘

L = Leader, F = Follower, P = Partition
```

## Producer Configuration

```python
from kafka import KafkaProducer
import json

producer = KafkaProducer(
    bootstrap_servers=['localhost:9092'],
    value_serializer=lambda v: json.dumps(v).encode('utf-8'),
    
    # Performance tuning
    batch_size=16384,           # Batch size in bytes
    linger_ms=10,               # Wait time to batch messages
    compression_type='snappy',  # Compress batches (gzip, snappy, lz4, zstd)
    
    # Reliability
    acks='all',                 # Wait for all replicas (-1, 0, 1, 'all')
    retries=3,                  # Retry on transient errors
    max_in_flight_requests_per_connection=5,
    
    # Idempotence (exactly-once)
    enable_idempotence=True,    # Prevent duplicates
)

# Send message
future = producer.send('orders', {'order_id': 123, 'amount': 99.99})

# Block until sent (synchronous)
record_metadata = future.get(timeout=10)
print(f"Sent to partition {record_metadata.partition} at offset {record_metadata.offset}")

producer.close()
```

## Consumer Configuration

```python
from kafka import KafkaConsumer
import json

consumer = KafkaConsumer(
    'orders',
    bootstrap_servers=['localhost:9092'],
    group_id='order-processors',
    value_deserializer=lambda m: json.loads(m.decode('utf-8')),
    
    # Offset management
    auto_offset_reset='earliest',  # 'earliest', 'latest', 'none'
    enable_auto_commit=False,       # Manual commit for control
    
    # Performance
    fetch_min_bytes=1024,           # Min data per fetch
    fetch_max_wait_ms=500,          # Max wait time
    max_poll_records=500,           # Records per poll
    
    # Session management
    session_timeout_ms=30000,       # Timeout for heartbeats
    heartbeat_interval_ms=10000,    # Heartbeat frequency
)

# Consume messages
for message in consumer:
    try:
        order = message.value
        process_order(order)
        
        # Manual commit after processing
        consumer.commit()
    except Exception as e:
        print(f"Error processing message: {e}")
        # Don't commit - message will be reprocessed

consumer.close()
```

## Use Cases

### Event Sourcing
Store all state changes as a sequence of events. Rebuild state by replaying events.

```python
# Event producer
producer.send('user-events', {
    'event_type': 'UserCreated',
    'user_id': 123,
    'email': 'alice@example.com',
    'timestamp': '2024-01-15T10:30:00Z'
})
```

### Change Data Capture (CDC)
Capture database changes and stream to Kafka using Debezium.

```bash
# Capture PostgreSQL changes
docker-compose -f connect/debezium-postgres.yml up -d
```

### Log Aggregation
Collect logs from multiple services into Kafka, then stream to Elasticsearch/S3.

```python
# Log producer
producer.send('application-logs', {
    'service': 'api-gateway',
    'level': 'ERROR',
    'message': 'Connection timeout',
    'timestamp': '2024-01-15T10:30:00Z'
})
```

### Metrics Collection
Send metrics to Kafka, aggregate with Kafka Streams, export to Prometheus.

```python
# Metrics producer
producer.send('app-metrics', {
    'metric': 'http_requests_total',
    'labels': {'method': 'GET', 'status': '200'},
    'value': 1,
    'timestamp': 1705318200
})
```

### Real-time Analytics
Process streaming data for real-time dashboards, anomaly detection, fraud detection.

```python
# Kafka Streams aggregation
from kafka import KafkaStreams

# Count orders per customer (5-minute windows)
streams = KafkaStreams()
orders_stream = streams.stream('orders')
customer_counts = orders_stream \
    .group_by(lambda order: order['customer_id']) \
    .window(minutes=5) \
    .count()
```

## Performance Tuning

### Producer Throughput
```python
# High-throughput producer
producer = KafkaProducer(
    batch_size=100000,          # Larger batches
    linger_ms=100,              # Wait longer to batch
    compression_type='lz4',     # Fast compression
    buffer_memory=67108864,     # 64 MB buffer
)
```

### Consumer Throughput
```python
# High-throughput consumer
consumer = KafkaConsumer(
    max_poll_records=5000,      # Fetch more records
    fetch_min_bytes=10240,      # 10 KB min fetch
    fetch_max_wait_ms=500,      # Wait for data
)
```

### Partition Strategy
```bash
# More partitions = more parallelism
# Rule of thumb: (desired throughput MB/s) / (throughput per consumer MB/s)

# Example: 100 MB/s desired, 10 MB/s per consumer → 10 partitions
kafka-topics.sh --create --topic high-throughput \
  --partitions 10 \
  --replication-factor 3
```

## Monitoring Kafka

```bash
# Monitor consumer lag (messages behind)
kafka-consumer-groups.sh \
  --bootstrap-server localhost:9092 \
  --describe \
  --group order-processors

# Key metrics to track:
# - Lag: messages not yet consumed
# - Throughput: messages/sec per topic
# - Disk usage: partition log sizes
# - Replication lag: follower behind leader
```

## Best Practices

### Topic Design
- **One topic per event type**: `user-created`, `order-placed`, not `events`
- **Partition by key**: Orders by `customer_id`, logs by `service_name`
- **Retention**: Default 7 days, adjust per topic (1 hour to infinite)
- **Compaction**: Enable for changelog topics (keeps latest per key)

### Reliability
- **Replication factor ≥ 3**: Survive 2 broker failures
- **min.insync.replicas = 2**: Ensure data on 2+ brokers
- **acks = all**: Producer waits for all replicas
- **enable.idempotence = true**: Prevent duplicates

### Security
- **TLS**: Encrypt data in transit
- **SASL**: Authenticate clients (PLAIN, SCRAM, GSSAPI)
- **ACLs**: Control topic access per user/group
- **Network isolation**: Kafka on private network

### Scalability
- **Add brokers**: Scale storage and throughput
- **Increase partitions**: Scale consumer parallelism (can't decrease!)
- **Consumer groups**: Add consumers to group for parallel processing
- **Monitoring**: Track lag, throughput, disk usage

## Integration with Other Modules

- **13-kubernetes**: Deploy Kafka on K8s with Strimzi operator
- **14-cicd**: Test Kafka producers/consumers in pipelines
- **04-monitoring**: Export Kafka metrics to Prometheus
- **16-message-queues**: Compare Kafka vs RabbitMQ vs Redis

## Resources

- [Official Kafka Docs](https://kafka.apache.org/documentation/)
- [Confluent Platform](https://docs.confluent.io/)
- [Kafka: The Definitive Guide](https://www.confluent.io/resources/kafka-the-definitive-guide/)
- [Strimzi (Kafka on K8s)](https://strimzi.io/)

## Next Steps

After mastering Kafka:
1. **Kafka Streams** — Build stream processing applications
2. **Kafka Connect** — Integrate with databases, S3, Elasticsearch
3. **Schema Registry** — Manage Avro/Protobuf schemas
4. **ksqlDB** — SQL for stream processing
5. **Kubernetes** — Deploy Kafka on K8s with Strimzi
