# Message Queues — Asynchronous Communication Patterns

Master RabbitMQ, Redis, and NATS for building decoupled, scalable microservices. Learn when to use queues vs streams, and which message broker fits your use case.

## Why Message Queues?

In distributed systems, you need to:
- **Decouple** services so they can scale independently
- **Handle traffic spikes** with buffering
- **Guarantee delivery** even if consumers are offline
- **Load balance** work across multiple workers
- **Retry** failed operations automatically
- **Process** messages in order (when needed)

Message queues solve these problems. They're simpler than Kafka for task queues and RPC-style communication.

## Queue vs Stream

| Feature | Message Queue (RabbitMQ) | Event Stream (Kafka) |
|---------|-------------------------|---------------------|
| **Use case** | Task distribution, RPC | Event sourcing, analytics |
| **Message lifetime** | Deleted after consumption | Retained (hours to forever) |
| **Consumers** | Competing consumers | Multiple independent consumers |
| **Replay** | Not possible | Can replay from any offset |
| **Ordering** | Queue-level or none | Partition-level |
| **Throughput** | 10K-50K msg/sec | 100K-1M+ msg/sec |
| **Complexity** | Low | Medium-High |

**Rule of thumb**: Use queues for work distribution (send email, resize image). Use streams for events (user signed up, order placed).

## Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Docker | 24.x+ | [docs.docker.com](https://docs.docker.com/engine/install/) |
| Docker Compose | v2.x+ | Included with Docker Desktop |
| Python | 3.8+ | `sudo dnf install python3` |

## Module Structure

```
16-message-queues/
├── README.md                    # You are here
│
├── rabbitmq/                    # RabbitMQ (AMQP protocol)
│   ├── docker-compose.yml       # RabbitMQ + Management UI
│   ├── basic-queue.py           # Simple producer/consumer
│   ├── work-queue.py            # Task distribution
│   ├── publish-subscribe.py     # Fanout exchange
│   ├── routing.py               # Direct exchange (routing keys)
│   ├── topics.py                # Topic exchange (patterns)
│   ├── rpc.py                   # Request/Reply pattern
│   ├── dead-letter.py           # Dead letter queue
│   ├── priority-queue.py        # Priority queue
│   └── cluster/                 # High availability setup
│
├── redis/                       # Redis (in-memory data store)
│   ├── docker-compose.yml       # Redis + Sentinel (HA)
│   ├── pub-sub.py               # Publish/Subscribe
│   ├── streams.py               # Redis Streams (Kafka-like)
│   ├── task-queue.py            # Task queue with Celery
│   ├── rate-limiting.py         # Rate limiting with Redis
│   ├── caching.py               # Cache-aside pattern
│   └── leaderboard.py           # Sorted sets for rankings
│
└── nats/                        # NATS (cloud-native messaging)
    ├── docker-compose.yml       # NATS server
    ├── pub-sub.py               # Simple pub/sub
    ├── request-reply.py         # Request/Reply
    ├── queue-groups.py          # Load balanced queue
    ├── jetstream.py             # Persistent messaging
    └── key-value.py             # Key-Value store
```

## Quick Start - RabbitMQ

### 1. Start RabbitMQ

```bash
cd rabbitmq/
docker-compose up -d

# Access management UI at http://localhost:15672
# Login: guest / guest
```

### 2. Basic Producer/Consumer

**Producer**:
```python
import pika

# Connect to RabbitMQ
connection = pika.BlockingConnection(pika.ConnectionParameters('localhost'))
channel = connection.channel()

# Declare queue (idempotent)
channel.queue_declare(queue='tasks', durable=True)

# Publish message
message = "Process order #12345"
channel.basic_publish(
    exchange='',
    routing_key='tasks',
    body=message,
    properties=pika.BasicProperties(
        delivery_mode=2,  # Make message persistent
    )
)
print(f"Sent: {message}")

connection.close()
```

**Consumer**:
```python
import pika
import time

connection = pika.BlockingConnection(pika.ConnectionParameters('localhost'))
channel = connection.channel()

channel.queue_declare(queue='tasks', durable=True)

def callback(ch, method, properties, body):
    print(f"Received: {body.decode()}")
    time.sleep(body.count(b'.'))  # Simulate work
    print("Done")
    ch.basic_ack(delivery_tag=method.delivery_tag)

# Fair dispatch: don't give new task until current one is done
channel.basic_qos(prefetch_count=1)

channel.basic_consume(queue='tasks', on_message_callback=callback)

print('Waiting for messages. Press Ctrl+C to exit.')
channel.start_consuming()
```

### 3. Work Queue (Multiple Workers)

```bash
# Start 3 workers
python3 work-queue.py &
python3 work-queue.py &
python3 work-queue.py &

# Send tasks
python3 send-tasks.py

# RabbitMQ distributes tasks round-robin across workers
```

## RabbitMQ Exchange Types

### 1. Direct Exchange (Routing)

```python
# Publisher
channel.exchange_declare(exchange='logs_direct', exchange_type='direct')
channel.basic_publish(exchange='logs_direct', routing_key='error', body=message)

# Consumer 1: only ERROR logs
channel.queue_bind(exchange='logs_direct', queue='errors', routing_key='error')

# Consumer 2: ERROR and WARNING logs
channel.queue_bind(exchange='logs_direct', queue='important', routing_key='error')
channel.queue_bind(exchange='logs_direct', queue='important', routing_key='warning')
```

### 2. Topic Exchange (Pattern Matching)

```python
# Publisher
channel.exchange_declare(exchange='logs_topic', exchange_type='topic')
channel.basic_publish(exchange='logs_topic', routing_key='app.error.database', body=message)

# Consumer: match patterns
channel.queue_bind(exchange='logs_topic', queue='all_errors', routing_key='*.error.*')
channel.queue_bind(exchange='logs_topic', queue='app_logs', routing_key='app.#')

# Wildcards: * = one word, # = zero or more words
```

### 3. Fanout Exchange (Broadcast)

```python
# Publisher
channel.exchange_declare(exchange='notifications', exchange_type='fanout')
channel.basic_publish(exchange='notifications', routing_key='', body=message)

# All bound queues receive the message
channel.queue_bind(exchange='notifications', queue='email_queue')
channel.queue_bind(exchange='notifications', queue='sms_queue')
channel.queue_bind(exchange='notifications', queue='push_queue')
```

## Quick Start - Redis

### 1. Start Redis

```bash
cd redis/
docker-compose up -d

# Connect with CLI
docker exec -it redis redis-cli
```

### 2. Publish/Subscribe

**Publisher**:
```python
import redis

r = redis.Redis(host='localhost', port=6379, decode_responses=True)

# Publish to channel
r.publish('news', 'Breaking news!')
```

**Subscriber**:
```python
import redis

r = redis.Redis(host='localhost', port=6379, decode_responses=True)
pubsub = r.pubsub()

# Subscribe to channel
pubsub.subscribe('news')

for message in pubsub.listen():
    if message['type'] == 'message':
        print(f"Received: {message['data']}")
```

### 3. Redis Streams (Kafka-like)

**Producer**:
```python
import redis

r = redis.Redis(host='localhost', port=6379)

# Add message to stream
message_id = r.xadd('orders', {'order_id': 123, 'amount': 99.99})
print(f"Message ID: {message_id}")
```

**Consumer**:
```python
import redis

r = redis.Redis(host='localhost', port=6379, decode_responses=True)

# Consumer group (parallel processing)
r.xgroup_create('orders', 'processors', id='0', mkstream=True)

while True:
    # Read new messages
    messages = r.xreadgroup(
        groupname='processors',
        consumername='worker-1',
        streams={'orders': '>'},
        count=10,
        block=1000
    )
    
    for stream, msgs in messages:
        for msg_id, data in msgs:
            print(f"Processing: {data}")
            # Acknowledge message
            r.xack('orders', 'processors', msg_id)
```

## Quick Start - NATS

### 1. Start NATS

```bash
cd nats/
docker-compose up -d
```

### 2. Publish/Subscribe

**Publisher**:
```python
import nats
import asyncio

async def main():
    nc = await nats.connect("nats://localhost:4222")
    
    # Publish message
    await nc.publish("updates", b"New version released")
    
    await nc.close()

asyncio.run(main())
```

**Subscriber**:
```python
import nats
import asyncio

async def main():
    nc = await nats.connect("nats://localhost:4222")
    
    async def message_handler(msg):
        print(f"Received: {msg.data.decode()}")
    
    # Subscribe to subject
    await nc.subscribe("updates", cb=message_handler)
    
    # Keep running
    await asyncio.sleep(60)
    await nc.close()

asyncio.run(main())
```

### 3. Request/Reply (RPC)

**Service**:
```python
async def main():
    nc = await nats.connect("nats://localhost:4222")
    
    async def request_handler(msg):
        # Process request
        response = f"Processed: {msg.data.decode()}"
        await nc.publish(msg.reply, response.encode())
    
    await nc.subscribe("requests", cb=request_handler)
    await asyncio.sleep(60)
```

**Client**:
```python
async def main():
    nc = await nats.connect("nats://localhost:4222")
    
    # Send request, wait for response
    response = await nc.request("requests", b"Hello", timeout=1)
    print(f"Response: {response.data.decode()}")
    
    await nc.close()
```

## Use Cases by Broker

### RabbitMQ Best For
- **Task queues**: Email sending, image processing, report generation
- **RPC**: Request/Reply between microservices
- **Routing**: Complex message routing based on headers/topics
- **Enterprise integration**: AMQP standard, supports transactions

### Redis Best For
- **Caching**: Session storage, database query cache
- **Rate limiting**: API rate limiting, throttling
- **Leaderboards**: Gaming scores, rankings
- **Real-time analytics**: Counting, trending, hot items
- **Simple pub/sub**: Chat, notifications

### NATS Best For
- **Cloud-native**: Kubernetes-native, lightweight
- **IoT**: Low overhead, millions of connections
- **Request/Reply**: Fast RPC (<1ms latency)
- **Observability**: Metrics, logs, traces collection

## Comparison Table

| Feature | RabbitMQ | Redis | NATS |
|---------|----------|-------|------|
| **Protocol** | AMQP | Custom | Custom |
| **Persistence** | Yes | Optional | JetStream only |
| **Throughput** | 10-50K/s | 100K-1M/s | 10M+/s |
| **Latency** | 1-5ms | <1ms | <1ms |
| **Ordering** | Queue-level | Stream-level | No guarantee |
| **Clustering** | Built-in | Sentinel/Cluster | Built-in |
| **Memory usage** | Medium | High | Low |
| **Complexity** | Medium | Low | Low |

## Best Practices

### RabbitMQ
- **Durable queues + persistent messages**: Survive restarts
- **Prefetch count = 1**: Fair dispatch to workers
- **Dead letter queues**: Handle failed messages
- **Monitoring**: Queue depth, consumer count, message rate

### Redis
- **Persistence**: Enable RDB or AOF for durability
- **Memory management**: Set maxmemory-policy (allkeys-lru)
- **Connection pooling**: Reuse connections
- **Sentinel or Cluster**: High availability

### NATS
- **JetStream**: Enable for persistence and replay
- **Queue groups**: Load balancing
- **Leaf nodes**: Connect edge locations
- **Monitoring**: nats-top, Prometheus exporter

## Integration with Other Modules

- **01-docker**: Run message brokers in containers
- **13-kubernetes**: Deploy message queues on K8s
- **14-cicd**: Test message handling in pipelines
- **15-kafka**: Compare with Kafka for event streaming

## Resources

- [RabbitMQ Tutorials](https://www.rabbitmq.com/getstarted.html)
- [Redis Documentation](https://redis.io/documentation)
- [NATS Documentation](https://docs.nats.io/)
- [Enterprise Integration Patterns](https://www.enterpriseintegrationpatterns.com/)

## Next Steps

After mastering message queues:
1. **Kafka** (module 15) — Event streaming for analytics
2. **Kubernetes** (module 13) — Deploy message brokers at scale
3. **Databases** (module 18) — Integrate queues with databases
